package storage

import "core:encoding/endian"

Serializer :: struct {
	buf: [dynamic]u8,
}

User :: struct {
	id:   u32,
	name: string,
}

Write_buf :: proc(s: ^Serializer, val: User) {
	temp: [4]u8
	endian.unchecked_put_u32le(temp[:], val.id)
	append(&s.buf, ..temp[:])

	endian.unchecked_put_u32le(temp[:], u32(len(val.name)))
	append(&s.buf, ..temp[:])

	append(&s.buf, ..transmute([]u8)val.name)
}
