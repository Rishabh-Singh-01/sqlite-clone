// ----- SERIALIZATION -----
// Utilities for serializing table schemas and row data into byte buffers.
package codec

import "../../db/row/"
import "../../db/schema/"
import "core:encoding/endian"

User :: struct {
	id:   u32,
	name: string,
}

get_user_serialized_size :: proc(val: User) -> int {
	return 4 + 4 + len(val.name)
}

@(private)
_CODEC_SER_ROW_VALUE_INT_SIZE :: 4

@(private)
_CODEC_SER_ROW_VALUE_NAME_LEN_SIZE :: 4

serialize_row :: proc(r: row.Row, buf: []u8, offset: u32) {
	off := offset
	for val in r.value {
		switch v in val {
		case i32:
			{
				endian.put_i32(buf[off:], .Little, v)
				off += _CODEC_SER_ROW_VALUE_INT_SIZE
			}
		case string:
			{
				endian.unchecked_put_u32le(buf[off:], u32(len(v)))
				off += _CODEC_SER_ROW_VALUE_NAME_LEN_SIZE

				copy(buf[off:], transmute([]u8)v)
				off += u32(len(v))
			}
		}
	}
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

serialize_num :: proc(num: u32, offset: u32, buf: []u8) {
	endian.unchecked_put_u32le(buf[offset:offset + 4], num)
}

get_schema_serialized_len :: proc(sc: schema.Schema) -> u32 {
	len := u32(0)
	for col in sc.columns {
		len += schema.SCHEMA_COL_TYPE_LEN_SIZE
		len += schema.SCHEMA_COL_NAME_LEN_SIZE
		len += col.name_len
	}
	return len
}

serialize_schema :: proc(sc: schema.Schema, buf: []u8, offset: u32) {
	off := offset
	endian.unchecked_put_u32le(buf[off:], sc.column_counts)
	off += schema.SCHEMA_COL_COUNT_LEN_SIZE
	for col in sc.columns {
		endian.unchecked_put_u32le(buf[off:], schema.get_schema_column_type_num(col.type))
		off += schema.SCHEMA_COL_TYPE_LEN_SIZE
		endian.unchecked_put_u32le(buf[off:], col.name_len)
		off += schema.SCHEMA_COL_NAME_LEN_SIZE
		copy(buf[off:], col.name[:])
		off += col.name_len
	}
}
