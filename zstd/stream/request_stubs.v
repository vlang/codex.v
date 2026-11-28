module stream

import compress.zstd
import std_io

// STUB: zstd::stream::encode_all for Cursor<&[u8]>. Use the bundled native zstd
// streaming codec, with Rust's single-threaded defaults and no frame checksum.
// Supplying input before ending the frame preserves streaming's unknown size.
pub fn encode_all(cursor std_io.Cursor, level int) ![]u8 {
	mut context := zstd.new_cctx(compression_level: level, nb_threads: 0, checksum_flag: false)!
	defer { context.free_cctx() }
	mut input := zstd.InBuffer{ src: cursor.data, size: uint(cursor.len) }
	mut buffer := []u8{len: 131_591}
	mut result := []u8{}
	for input.pos < input.size {
		mut output := zstd.OutBuffer{ dst: buffer.data, size: uint(buffer.len) }
		context.compress_stream2(&output, &input, .continue)!
		result << buffer[..int(output.pos)]
	}
	for {
		mut output := zstd.OutBuffer{ dst: buffer.data, size: uint(buffer.len) }
		remaining := context.compress_stream2(&output, &input, .end)!
		result << buffer[..int(output.pos)]
		if remaining == 0 {
			break
		}
	}
	return result
}

// STUB: zstd::stream::decode_all for the source's exact-byte round-trip tests.
// Streaming accepts unknown-size frames, empty bodies, and concatenated frames.
pub fn decode_all(cursor std_io.Cursor) ![]u8 {
	mut context := zstd.new_dctx()!
	defer { context.free_dctx() }
	mut input := zstd.InBuffer{ src: cursor.data, size: uint(cursor.len) }
	mut buffer := []u8{len: 131_072}
	mut result := []u8{}
	mut remaining := uint(0)
	for input.pos < input.size {
		mut output := zstd.OutBuffer{ dst: buffer.data, size: uint(buffer.len) }
		remaining = context.decompress_stream(&output, &input)!
		result << buffer[..int(output.pos)]
	}
	if remaining != 0 {
		return error('incomplete frame')
	}
	return result
}
