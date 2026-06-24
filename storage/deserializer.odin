package storage

import "core:encoding/endian"
import "core:fmt"
Deserializer :: struct {
	data: []u8,
	pos:  int,
}

Read_file :: proc(d: ^Deserializer) {
	id, _ := endian.get_u32(d.data[d.pos:d.pos + 4], .Little)
	d.pos += 4
	str_len, _ := endian.get_u32(d.data[d.pos:d.pos + 4], .Little)
	d.pos += 4

	str := string(d.data[d.pos:d.pos + int(str_len)])
	fmt.println("Id: ", id)
	fmt.println("Str len: ", str_len)
	fmt.println("Str: ", str)
}
