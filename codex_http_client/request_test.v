module codex_http_client

import bytes
import http
import http.header
import serde_json
import std_io
import std_time
import tracing
import zstd.stream

fn request_test_model() !serde_json.Value {
	text := '{"model":"test-model"}'
	return serde_json.from_str(&text)
}

// Rust's assertions borrow request.body. Inspect the Option only while its
// enclosing owner is borrowed: returning &body would heap-promote a shallow
// copy of the Option binding and let V drop both the copy and the owner.
// Borrow the unwrapped payload locally so that it stays a non-owning view.
fn assert_request_json_body(request &Request, model &serde_json.Value) {
	body := &(request.body or { panic('expected a request body') })
	assert body.kind == .json
	json := body.json()
	assert json.has_value
	assert json.value.equals(model)
}

fn assert_stored_compressed_request_body(request &Request) ! {
	body := &(request.body or { panic('expected a request body') })
	assert body.kind == .encoded_json
	decompressed := stream.decode_all(std_io.Cursor.new(body.encoded_value.as_bytes()))!
	assert decompressed == '{"model":"test-model"}'.bytes()
}

fn test_prepare_body_for_send_serializes_json_and_sets_content_type() ! {
	model := request_test_model()!
	request := Request.new(http.method_post.clone(), 'https://example.com/v1/responses').with_json(&model)
	prepared := request.prepare_body_for_send()!
	expected_bytes := '{"model":"test-model"}'.bytes()
	assert prepared.body_bytes() == bytes.Bytes.from_static(&expected_bytes)
	assert prepared.headers.get(&header.content_type).to_str()! == 'application/json'
	assert_request_json_body(&request, &model)
	assert request.compression == .none
}

fn test_prepare_body_for_send_rejects_existing_content_encoding_when_compressing() ! {
	model := request_test_model()!
	mut request := Request.new(http.method_post.clone(), 'https://example.com/v1/responses').with_json(&model).with_compression(.zstd)
	encoding := 'gzip'
	request.headers.insert(&header.content_encoding, http.HeaderValue.from_static(&encoding))
	if _ := request.prepare_body_for_send() {
		assert false, 'conflicting content-encoding should fail'
	} else {
		assert err.msg() == 'request compression was requested but content-encoding is already set'
	}
}

fn test_into_prepared_stores_compressed_body_for_reuse() ! {
	model := request_test_model()!
	body := EncodedJsonBody.encode(&model)!
	mut request := Request.new(http.method_post.clone(), 'https://example.com/v1/responses').with_compression(.zstd)
	request.body = RequestBody.encoded_json(body)
	prepared := request.into_prepared()!
	assert_stored_compressed_request_body(&prepared)!
	assert prepared.compression == .none
	assert prepared.headers.get(&header.content_encoding).to_str()! == 'zstd'
	assert prepared.headers.get(&header.content_type).to_str()! == 'application/json'
}

fn test_borrowed_json_and_prepared_retry_owners_remain_reusable() ! {
	mut input := '{"model":"test-model","messages":["owned input"]}'
	$if ownership ? {
		input = input.to_owned()
	}
	model := serde_json.from_str(&input)!
	encoded := EncodedJsonBody.encode(&model)!
	second_encoded := EncodedJsonBody.encode(&model)!
	assert encoded == second_encoded
	assert *encoded.as_bytes() == *second_encoded.as_bytes()
	assert model.to_string() == input
	mut request := Request.new(http.method_post.clone(), 'https://example.com/v1/responses').with_compression(.zstd)
	request.body = RequestBody.encoded_json(encoded)
	request.timeout = std_time.Duration.from_secs(30)
	prepared := request.into_prepared()!
	first_retry := prepared.clone()
	second_retry := prepared.clone()
	first_wire := first_retry.prepare_body_for_send()!
	second_wire := second_retry.prepare_body_for_send()!
	first_bytes := first_wire.body_bytes()
	second_bytes := second_wire.body_bytes()
	assert first_bytes == second_bytes
	assert first_bytes.as_bytes().data == second_bytes.as_bytes().data
	assert (first_retry.timeout or { panic('expected timeout') }) == std_time.Duration.from_secs(30)
	assert first_retry.url == 'https://example.com/v1/responses'
	assert prepared.headers.get(&header.content_encoding).to_str()! == 'zstd'
	assert stream.decode_all(std_io.Cursor.new(first_bytes.as_bytes()))! == input.bytes()
	assert model.to_string() == input
}

fn test_preparing_json_retains_original_owner_and_preserves_content_type() ! {
	model := request_test_model()!
	mut request := Request.new(http.method_post.clone(), 'https://example.com').with_json(&model)
	name := 'Content-Type'
	content_type := 'application/custom+json'
	request.headers.insert(&name, http.HeaderValue.from_static(&content_type))
	first := request.prepare_body_for_send()!
	second := request.prepare_body_for_send()!
	assert first == second
	assert first.headers.get(&header.content_type).to_str()! == 'application/custom+json'
	assert request.headers.values.len == 1
	assert_request_json_body(&request, &model)
	assert model.to_string() == '{"model":"test-model"}'
}

fn test_raw_and_absent_bodies_preserve_headers_and_compression_rules() ! {
	mut raw := Request.new(http.method_post.clone(), 'https://example.com').with_raw_body([
		u8(0),
		128,
		255,
	])
	content_type := 'application/octet-stream'
	raw.headers.insert(&header.content_type, http.HeaderValue.from_static(&content_type))
	prepared := raw.prepare_body_for_send()!
	assert *prepared.body_bytes().as_bytes() == [u8(0), 128, 255]
	assert prepared.headers.get(&header.content_type).to_str()! == 'application/octet-stream'
	raw.compression = .zstd
	if _ := raw.prepare_body_for_send() {
		assert false, 'raw request compression should fail'
	} else {
		assert err.msg() == 'request compression cannot be used with raw bodies'
	}
	absent := Request.new(http.method_get.clone(), 'https://example.com').with_compression(.zstd)
	no_body := absent.prepare_body_for_send()!
	assert no_body.body == none
	assert no_body.body_bytes().len() == 0
	assert no_body.headers.values.len == 0
	assert absent.compression == .zstd
	prepared_absent := absent.into_prepared()!
	assert prepared_absent.body == none
	assert prepared_absent.compression == .none
}

struct RequestFailingSerializer {}

fn (_ &RequestFailingSerializer) serialize_json() !string {
	return error('request serializer failed')
}

struct RequestCustomSerializer {
	value string
}

fn (value &RequestCustomSerializer) serialize_json() !string {
	return '{"custom":' + serde_json.quote_string(&value.value) + '}'
}

fn test_custom_serialization_and_error_paths_follow_source() ! {
	mut input := 'owned custom value'
	$if ownership ? {
		input = input.to_owned()
	}
	value := RequestCustomSerializer{ value: input }
	first := EncodedJsonBody.encode(&value)!
	second := EncodedJsonBody.encode(&value)!
	assert *first.as_bytes() == '{"custom":"owned custom value"}'.bytes()
	assert *first.as_bytes() == *second.as_bytes()
	request := Request.new(http.method_post.clone(), 'https://example.com').with_json(&value)
	assert *request.prepare_body_for_send()!.body_bytes().as_bytes() == *first.as_bytes()
	assert value.value == 'owned custom value'
	failure := RequestFailingSerializer{}
	if _ := EncodedJsonBody.encode(&failure) {
		assert false, 'encode should preserve serializer errors'
	} else {
		assert err.msg() == 'request serializer failed'
	}
	cleared := request.with_json(&failure)
	assert cleared.body == none
}

fn test_trace_retains_original_json_and_retry_skips_compression() ! {
	tracing.fixture_begin_request_trace(true)
	defer { tracing.fixture_take_request_trace() }
	model := request_test_model()!
	request := Request.new(http.method_post.clone(), 'https://example.com').with_json(&model).with_compression(.zstd).into_prepared()!
	assert_trace_retained_request_body(&request)!
}

fn assert_trace_retained_request_body(request &Request) ! {
	body := &(request.body or { panic('expected a request body') })
	assert body.kind == .encoded_json
	assert *body.encoded_value.trace_bytes() == '{"model":"test-model"}'.bytes()
	assert *body.encoded_value.as_bytes() != *body.encoded_value.trace_bytes()
	mut retry := request.clone()
	retry.compression = .zstd
	wire := retry.prepare_body_for_send()!
	assert wire.body_bytes().as_bytes().data == body.encoded_value.as_bytes().data
	events := tracing.fixture_take_request_trace()
	assert events.len == 1
	assert events[0].pre_compression_bytes == '{"model":"test-model"}'.len
	assert events[0].post_compression_bytes == body.encoded_value.as_bytes().len
}

fn test_trace_disabled_retains_only_wire_body_and_plain_trace_uses_json() ! {
	tracing.fixture_begin_request_trace(false)
	defer { tracing.fixture_take_request_trace() }
	model := request_test_model()!
	plain := EncodedJsonBody.encode(&model)!
	assert plain.trace_bytes().data == plain.as_bytes().data
	mut request := Request.new(http.method_post.clone(), 'https://example.com').with_compression(.zstd)
	request.body = RequestBody.encoded_json(plain)
	prepared := request.into_prepared()!
	assert_untraced_request_body(&prepared)
}

fn assert_untraced_request_body(request &Request) {
	body := &(request.body or { panic('expected a request body') })
	assert body.encoded_value.trace_bytes == none
	assert body.encoded_value.trace_bytes().data == body.encoded_value.as_bytes().data
}

fn test_response_clone_shares_body_bytes_and_owns_headers() ! {
	response := Response{
		status:  http.StatusCode.from_response(201)
		headers: http.HeaderMap{
			values: {
				'content-type': 'application/json'
			}
		}
		body:    bytes.Bytes.from('response'.bytes())
	}
	copy := response.clone()
	assert copy.status == response.status
	assert copy.headers.equals(&response.headers)
	assert copy.body == response.body
	assert copy.body.as_bytes().data == response.body.as_bytes().data
}

fn test_update_client_response_adapter_keeps_its_source_shaped_api() ! {
	set_updates_transport_fixture([UpdatesResponseFixture{ status: 201, body: '{"model":"test-model"}' }])
	defer { clear_updates_transport_fixture() }
	factory := HttpClientFactory.new(.reqwest_default)
	pool := RouteAwareClientPool.new_without_redirects(factory, .other)
	url := 'https://example.com/version.json'
	response := pool.get(&url).send()!
	assert response.status().is_success()
	parsed := response.error_for_status()!.json[serde_json.Value](serde_json.from_str)!
	expected := request_test_model()!
	assert parsed.equals(&expected)
	observations := updates_request_observations()
	assert observations.len == 1
	assert observations[0].url == url
}
