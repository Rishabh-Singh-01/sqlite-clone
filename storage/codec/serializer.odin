package codec

import "core:encoding/endian"

User :: struct {
	id:   u32,
	name: string,
}

get_serialized_size :: proc(val: User) -> int {
	return 4 + 4 + len(val.name)
}

serialize_num :: proc(num: ^u32, offset: ^u32, buf: []u8) {
	endian.unchecked_put_u32le(buf[offset^:offset^ + 4], num^)
}

serialize :: proc(val: User, buf: []u8, offset: ^u32) {
	endian.unchecked_put_u32le(buf[offset^:], val.id)
	offset^ += 4

	endian.unchecked_put_u32le(buf[offset^:], u32(len(val.name)))
	offset^ += 4

	copy(buf[offset^:], transmute([]u8)val.name)
	offset^ += u32(len(val.name))
}
