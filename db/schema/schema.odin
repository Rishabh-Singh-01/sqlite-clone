// ----- SCHEMA DEFINITIONS -----
// Structures and constants for defining table schemas.
package schema

// ----- SCHEMA CONSTANTS -----
SCHEMA_COL_COUNT_LEN_SIZE :: 4
SCHEMA_COL_TYPE_LEN_SIZE :: 4
SCHEMA_COL_NAME_LEN_SIZE :: 4

// Schema_Column_Type represents the supported data types for a column.
Schema_Column_Type :: enum {
	Text,
	Int,
	Invalid,
}

// Schema_Column describes a single column in a table schema.
Schema_Column :: struct {
	type:     Schema_Column_Type,
	name_len: u32,
	name:     string,
}

// Schema describes the full structure of a table, including column definitions.
Schema :: struct {
	column_counts: u32,
	columns:       []Schema_Column,
}

get_schema_column_type_num :: proc(type: Schema_Column_Type) -> u32 {
	switch type {
	case Schema_Column_Type.Int:
		return 0
	case Schema_Column_Type.Text:
		return 1
	case Schema_Column_Type.Invalid:
		return 998
	case:
		return 999
	}
}

get_schema_column_type_from_num :: proc(type: u32) -> Schema_Column_Type {
	switch type {
	case 0:
		return Schema_Column_Type.Int
	case 1:
		return Schema_Column_Type.Text
	case:
		panic("Should have valid column type")
	}
}

build_schema_column :: proc(type: Schema_Column_Type, name: string) -> Schema_Column {
	return Schema_Column{type = type, name_len = u32(len(name)), name = name}
}

build_schema_full :: proc(sc_cols: []Schema_Column) -> Schema {
	return Schema{column_counts = u32(len(sc_cols)), columns = sc_cols}
}

build_schema :: proc(sc_cols: ..Schema_Column) -> Schema {
	return Schema{column_counts = u32(len(sc_cols)), columns = sc_cols}
}
