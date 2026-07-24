// ----- DESERIALIZATION -----
// Utilities for reading data out of binary formats.
package codec

import "core:encoding/endian"
import "core:fmt"

debug_print_row :: proc(buf: []u8, offset: ^u32) {
	id, _ := endian.get_u32(buf[offset^:offset^ + 4], .Little)
	offset^ += 4
	str_len, _ := endian.get_u32(buf[offset^:offset^ + 4], .Little)
	offset^ += 4

	str := string(buf[offset^:offset^ + str_len])
	offset^ += str_len

	fmt.printfln("Slot => Id: %d, Name: %s", id, str)
}
