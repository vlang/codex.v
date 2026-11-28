module stream

import std_io

fn test_stream_codec_handles_empty_and_multiple_output_buffers() ! {
	empty := []u8{}
	compressed_empty := encode_all(std_io.Cursor.new(&empty), 3)!
	assert decode_all(std_io.Cursor.new(&compressed_empty))! == empty
	input := 'request body content '.repeat(50_000).bytes()
	compressed := encode_all(std_io.Cursor.new(&input), 3)!
	assert compressed.len < input.len
	assert decode_all(std_io.Cursor.new(&compressed))! == input
	assert input.len == 1_050_000
}

fn test_stream_codec_accepts_concatenated_frames_and_rejects_truncation() ! {
	first := 'first'.bytes()
	second := 'second'.bytes()
	mut encoded := encode_all(std_io.Cursor.new(&first), 3)!
	second_encoded := encode_all(std_io.Cursor.new(&second), 3)!
	encoded << second_encoded
	assert decode_all(std_io.Cursor.new(&encoded))! == 'firstsecond'.bytes()
	encoded.delete_last()
	if _ := decode_all(std_io.Cursor.new(&encoded)) {
		assert false, 'a truncated frame must fail'
	} else {
		assert err.msg().len > 0
	}
	invalid := [u8(0), 1, 2, 3, 4, 5]
	if _ := decode_all(std_io.Cursor.new(&invalid)) {
		assert false, 'invalid compressed bytes must fail'
	} else {
		assert err.msg().len > 0
	}
}
