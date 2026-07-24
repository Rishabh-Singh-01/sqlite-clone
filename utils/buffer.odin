// ----- BUFFER UTILITIES -----
// Utilities for writing and reading little-endian u32 values to/from byte slices.
package utils

import "core:encoding/endian"

// Writes a u32 value in little-endian format to a byte slice at the given offset.
write_u32le :: proc(offset_start: u32, len: u32, val: u32, buf: []u8) {
	endian.unchecked_put_u32le(buf[offset_start:offset_start + len], val)
}

// Writes a u32 value in little-endian format to a byte slice and returns the advanced offset.
write_u32le_adv :: proc(
	offset_start: u32,
	len: u32,
	val: u32,
	buf: []u8,
) -> u32 {
	endian.unchecked_put_u32le(buf[offset_start:offset_start + len], val)
	return offset_start + len
}

// Reads a u32 value in little-endian format from a byte slice at the given offset.
read_u32le :: proc(buf: []u8, offset_start: u32, len: u32) -> u32 {
	return endian.unchecked_get_u32le(buf[offset_start:offset_start + len])
}
