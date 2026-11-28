module tracing

import math.unsigned
import sync

// STUB: tracing::debug! metadata for "Compressed request body with zstd".
pub struct CompressedRequestBody {
pub:
	pre_compression_bytes   int
	post_compression_bytes  int
	compression_duration_ms unsigned.Uint128
}

$if test {
	// STUB: typed subscriber fixture; the production tracing subscriber is untranslated.
	@[heap]
	struct RequestTraceFixture {
	mut:
		mutex         &sync.Mutex = sync.new_mutex()
		trace_enabled bool
		capture_debug bool
		events        []CompressedRequestBody
	}

	// STUB: subscriber observations are disabled until a request test enables them.
	const request_trace_fixture = &RequestTraceFixture{}

	// STUB: configures only the request target's trace/debug test subscriber.
	pub fn fixture_begin_request_trace(trace_enabled bool) {
		unsafe {
			mut fixture := request_trace_fixture
			fixture.mutex.lock()
			defer { fixture.mutex.unlock() }
			fixture.trace_enabled = trace_enabled
			fixture.capture_debug = true
			fixture.events = []CompressedRequestBody{}
		}
	}

	// STUB: transfers captured debug events and restores the disabled subscriber.
	pub fn fixture_take_request_trace() []CompressedRequestBody {
		unsafe {
			mut fixture := request_trace_fixture
			fixture.mutex.lock()
			defer { fixture.mutex.unlock() }
			fixture.trace_enabled = false
			fixture.capture_debug = false
			events := fixture.events
			fixture.events = []CompressedRequestBody{}
			return events
		}
	}
}

// STUB: tracing::enabled!(target: "codex_http_client::transport", Level::TRACE).
// Without a translated production subscriber, this target is disabled.
pub fn enabled_http_transport_trace() bool {
	$if test {
		unsafe {
			mut fixture := request_trace_fixture
			fixture.mutex.lock()
			defer { fixture.mutex.unlock() }
			return fixture.trace_enabled
		}
	}
	return false
}

// STUB: tracing::debug!'s typed compression event reaches the subscriber boundary.
pub fn debug_compressed_request_body(event CompressedRequestBody) {
	$if test {
		unsafe {
			mut fixture := request_trace_fixture
			fixture.mutex.lock()
			defer { fixture.mutex.unlock() }
			if fixture.capture_debug {
				fixture.events << event
			}
		}
	}
}
