package schema

// ----- SCHEMA METHODS  ----- //
SCHEMA_COL_COUNT_LEN_SIZE :: 4

SCHEMA_COL_TYPE_LEN_SIZE :: 4

SCHEMA_COL_NAME_LEN_SIZE :: 4

Schema_Column_Type :: enum {
	Text,
	Int,
}

Schema_Column :: struct {
	type:     Schema_Column_Type,
	name_len: u32,
	name:     string,
}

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
