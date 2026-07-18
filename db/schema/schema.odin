package schema

// ----- SCHEMA METHODS  ----- //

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
