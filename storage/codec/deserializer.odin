package codec

import "core:encoding/endian"
import "core:fmt"

read_row :: proc(buf: []u8, offset: ^u32) {
	id, _ := endian.get_u32(buf[offset^:offset^ + 4], .Little)
	offset^ += 4
	str_len, _ := endian.get_u32(buf[offset^:offset^ + 4], .Little)
	offset^ += 4

	str := string(buf[offset^:offset^ + str_len])
	offset^ += str_len

	fmt.printfln("Id: %d, Name: %s", id, str)
}

convert_buf_into_u32le :: proc(buf: []u8, offset_start: u32, len: u32) -> u32 {
	return endian.unchecked_get_u32le(buf[offset_start:offset_start + len])
}
