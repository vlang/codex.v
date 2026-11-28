module codex_http_client

import bytes
import http
import http.header
import serde_json
import std_io
import std_time
import tracing
import zstd.stream

// A JSON request body serialized once into reference-counted bytes.
//
// Clones share the encoded allocation. Internally, the body can also hold the
// final compressed wire bytes while retaining the original JSON only when
// request-body trace logging is enabled.
pub struct EncodedJsonBody {
	bytes       bytes.Bytes
	trace_bytes ?bytes.Bytes
	prepared    bool
}

// Serializes `value` into a reusable JSON body.
pub fn EncodedJsonBody.encode[T](value &T) !EncodedJsonBody {
	encoded := serde_json.to_vec(value)!
	return EncodedJsonBody{ bytes: bytes.Bytes.from(encoded) }
}

// Returns the encoded bytes currently stored by this body.
pub fn (body &EncodedJsonBody) as_bytes() &[]u8 {
	return body.bytes.as_bytes()
}

// V has no pub(crate) visibility, so this crate-internal shared borrow is public.
pub fn (body &EncodedJsonBody) trace_bytes() &[]u8 {
	if trace_bytes := body.trace_bytes {
		return trace_bytes.as_bytes()
	}
	return body.bytes.as_bytes()
}

pub enum RequestCompression {
	none
	zstd
}

// A tagged payload retains the source enum's three variants and makes shared
// borrows explicit without moving a serde_json::Value or a Bytes owner.
pub enum RequestBodyKind {
	json
	encoded_json
	raw
}

pub struct RequestBody {
pub:
	kind          RequestBodyKind
	json_value    serde_json.Value
	encoded_value EncodedJsonBody
	raw_value     bytes.Bytes
}

pub fn RequestBody.json_value(value serde_json.Value) RequestBody {
	return RequestBody{ kind: .json, json_value: value }
}

pub fn RequestBody.encoded_json(value EncodedJsonBody) RequestBody {
	return RequestBody{ kind: .encoded_json, encoded_value: value }
}

pub fn RequestBody.raw(value bytes.Bytes) RequestBody {
	return RequestBody{ kind: .raw, raw_value: value }
}

pub fn (body &RequestBody) json() serde_json.BorrowedValue {
	if body.kind == .json {
		return serde_json.BorrowedValue{ has_value: true, value: &body.json_value }
	}
	return serde_json.BorrowedValue{}
}

pub struct PreparedRequestBody {
pub:
	headers http.HeaderMap
	body    ?bytes.Bytes
}

pub fn (prepared &PreparedRequestBody) body_bytes() bytes.Bytes {
	if body := prepared.body {
		return body.clone()
	}
	return bytes.Bytes{}
}

pub struct Request {
pub mut:
	method      http.Method
	url         string
	headers     http.HeaderMap
	body        ?RequestBody
	compression RequestCompression
	timeout     ?std_time.Duration
}

pub fn Request.new(method http.Method, url string) Request {
	return Request{ method: method, url: url, headers: http.HeaderMap.new() }
}

pub fn (request Request) with_json[T](body &T) Request {
	mut result := request
	result.body = none
	if value := serde_json.to_value(body) {
		result.body = RequestBody.json_value(value)
	}
	return result
}

pub fn (request Request) with_raw_body[T](body T) Request {
	mut result := request
	result.body = RequestBody.raw(bytes.into(body))
	return result
}

pub fn (request Request) with_compression(compression RequestCompression) Request {
	mut result := request
	result.compression = compression
	return result
}

// Prepares the body once and stores the exact bytes that will be sent.
//
// Cloning the returned request shares the body bytes, so retry attempts do
// not repeat JSON serialization or compression. Request-signing auth also
// sees the same final headers and bytes that the transport will send.
pub fn (request Request) into_prepared() !Request {
	trace := request.prepare_body_trace()!
	prepared := request.prepare_body_for_send()!
	mut body := ?RequestBody(none)
	if wire_body := prepared.body {
		if trace.is_json {
			body = RequestBody.encoded_json(EncodedJsonBody{ bytes: wire_body, trace_bytes: trace.trace_bytes, prepared: true })
		} else {
			body = RequestBody.raw(wire_body)
		}
	}
	mut result := request
	result.headers = prepared.headers
	result.body = body
	result.compression = .none
	return result
}

// Borrowing through the enclosing request keeps Option<RequestBody>'s payload
// owned by the request while V evaluates the source's trace-retention branch.
struct PreparedBodyTrace {
	is_json     bool
	trace_bytes ?bytes.Bytes
}

fn (request &Request) prepare_body_trace() !PreparedBodyTrace {
	mut is_json := false
	mut trace_bytes := ?bytes.Bytes(none)
	if body := request.body {
		is_json = body.kind in [.json, .encoded_json]
		if request.compression != .none && tracing.enabled_http_transport_trace() {
			match body.kind {
				.json {
					trace_bytes = bytes.Bytes.from(serde_json.to_vec(&body.json_value)!)
				}
				.encoded_json { trace_bytes = body.encoded_value.bytes.clone() }
				.raw {}
			}
		}
	}
	return PreparedBodyTrace{ is_json: is_json, trace_bytes: trace_bytes }
}

// Convert the request body into the exact bytes that will be sent.
//
// Auth schemes such as AWS SigV4 need to sign the final body bytes, including
// compression and content headers. Calling this method does not mutate the
// request.
pub fn (request &Request) prepare_body_for_send() !PreparedRequestBody {
	headers := request.headers.clone()
	if body := request.body {
		match body.kind {
			.raw {
				if request.compression != .none {
					return error('request compression cannot be used with raw bodies')
				}
				return PreparedRequestBody{ headers: headers, body: body.raw_value.clone() }
			}
			.json {
				encoded := EncodedJsonBody.encode(&body.json_value)!
				return request.prepare_encoded_json(headers, &encoded)
			}
			.encoded_json { return request.prepare_encoded_json(headers, &body.encoded_value) }
		}
	}
	return PreparedRequestBody{ headers: headers }
}

fn (request &Request) prepare_encoded_json(input_headers http.HeaderMap, body &EncodedJsonBody) !PreparedRequestBody {
	mut headers := input_headers
	if body.prepared {
		return PreparedRequestBody{ headers: headers, body: body.bytes.clone() }
	}
	mut wire_bytes := bytes.Bytes{}
	if request.compression != .none {
		if headers.contains_key(&header.content_encoding) {
			return error('request compression was requested but content-encoding is already set')
		}
		pre_compression_bytes := body.bytes.len()
		compression_start := std_time.Instant.now()
		zstd_encoding := 'zstd'
		compressed, content_encoding := match request.compression {
			.none { panic('guarded by compression != None') }
			.zstd {
				stream.encode_all(std_io.Cursor.new(body.as_bytes()), 3)!, http.HeaderValue.from_static(&zstd_encoding)
			}
		}
		post_compression_bytes := compressed.len
		compression_duration := compression_start.elapsed()
		headers.insert(&header.content_encoding, content_encoding)
		tracing.debug_compressed_request_body(tracing.CompressedRequestBody{
			pre_compression_bytes:   pre_compression_bytes
			post_compression_bytes:  post_compression_bytes
			compression_duration_ms: compression_duration.as_millis()
		})
		wire_bytes = bytes.Bytes.from(compressed)
	} else {
		wire_bytes = body.bytes.clone()
	}
	if !headers.contains_key(&header.content_type) {
		content_type := 'application/json'
		headers.insert(&header.content_type, http.HeaderValue.from_static(&content_type))
	}
	return PreparedRequestBody{ headers: headers, body: wire_bytes }
}

pub struct Response {
pub:
	status  http.StatusCode
	headers http.HeaderMap
	body    bytes.Bytes
}

// Rust derives Clone and equality; these implementations make every ownership
// boundary explicit while Bytes clones retain the same underlying allocation.
pub fn (body &EncodedJsonBody) clone() EncodedJsonBody {
	mut trace_bytes := ?bytes.Bytes(none)
	if trace := body.trace_bytes {
		trace_bytes = trace.clone()
	}
	return EncodedJsonBody{ bytes: body.bytes.clone(), trace_bytes: trace_bytes, prepared: body.prepared }
}

pub fn (left &EncodedJsonBody) == (right &EncodedJsonBody) bool {
	return left.bytes == right.bytes && left.trace_bytes == right.trace_bytes && left.prepared == right.prepared
}

pub fn (body &RequestBody) clone() RequestBody {
	return match body.kind {
		.json { RequestBody.json_value(body.json_value.clone()) }
		.encoded_json { RequestBody.encoded_json(body.encoded_value.clone()) }
		.raw { RequestBody.raw(body.raw_value.clone()) }
	}
}

pub fn (left &RequestBody) == (right &RequestBody) bool {
	if left.kind != right.kind {
		return false
	}
	return match left.kind {
		.json { left.json_value.equals(&right.json_value) }
		.encoded_json { left.encoded_value == right.encoded_value }
		.raw { left.raw_value == right.raw_value }
	}
}

pub fn (body &PreparedRequestBody) clone() PreparedRequestBody {
	mut wire_bytes := ?bytes.Bytes(none)
	if value := body.body {
		wire_bytes = value.clone()
	}
	return PreparedRequestBody{ headers: body.headers.clone(), body: wire_bytes }
}

pub fn (left &PreparedRequestBody) == (right &PreparedRequestBody) bool {
	return left.headers.equals(&right.headers) && left.body == right.body
}

pub fn (request &Request) clone() Request {
	mut body := ?RequestBody(none)
	if value := request.body {
		body = value.clone()
	}
	return Request{ method: request.method.clone(), url: request.url.clone(), headers: request.headers.clone(), body: body, compression: request.compression, timeout: request.timeout }
}

pub fn (response &Response) clone() Response {
	return Response{ status: response.status, headers: response.headers.clone(), body: response.body.clone() }
}
