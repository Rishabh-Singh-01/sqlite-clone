package codec

import "core:encoding/endian"

User :: struct {
	id:   u32,
	name: string,
}

get_serialized_size :: proc(val: User) -> int {
	return 4 + 4 + len(val.name)
}

serialize :: proc(val: User, buf: []u8, offset: u32) {
	off := offset
	endian.unchecked_put_u32le(buf[off:], val.id)
	off += 4

	endian.unchecked_put_u32le(buf[off:], u32(len(val.name)))
	off += 4

	copy(buf[off:], transmute([]u8)val.name)
	off += u32(len(val.name))
}

convert_u32le_into_buf :: proc(offset_start: u32, len: u32, val: u32, buf: []u8) {
	endian.unchecked_put_u32le(buf[offset_start:offset_start + len], val)
}

serialize_num :: proc(num: u32, offset: u32, buf: []u8) {
	endian.unchecked_put_u32le(buf[offset:offset + 4], num)
}
