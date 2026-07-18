package utils

import "core:encoding/endian"

convert_u32le_into_buf :: proc(offset_start: u32, len: u32, val: u32, buf: []u8) {
	endian.unchecked_put_u32le(buf[offset_start:offset_start + len], val)
}

convert_u32le_into_buf_ret_offset :: proc(
	offset_start: u32,
	len: u32,
	val: u32,
	buf: []u8,
) -> u32 {
	endian.unchecked_put_u32le(buf[offset_start:offset_start + len], val)
	return offset_start + len
}

convert_buf_into_u32le :: proc(buf: []u8, offset_start: u32, len: u32) -> u32 {
	return endian.unchecked_get_u32le(buf[offset_start:offset_start + len])
}
