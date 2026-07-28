package executor

import "../../db/engine/"
import "../../db/schema/"
import "../../sql/lexer/"
import "../../sql/parser/"
import "core:fmt"

@(private)
map_parser_data_type_to_schema_col_type :: proc(
	dt: parser.Table_Column,
) -> schema.Schema_Column_Type {
	if dt.data_type == parser.Table_Column_Data_Type.TEXT {
		return schema.Schema_Column_Type.Text
	}
	if dt.data_type == parser.Table_Column_Data_Type.INT {
		return schema.Schema_Column_Type.Int
	}
	return schema.Schema_Column_Type.Invalid
}

@(private)
execute_select_statement :: proc(db: ^engine.DB, st: parser.Select_Statement) {
	tb := engine.open_table(db, "user")
	engine.get_all(db, &tb)
}

@(private)
execute_create_statement :: proc(db: ^engine.DB, st: parser.Create_Statement) {
	schemas := make([]schema.Schema_Column, len(st.table_columns))
	defer (delete(schemas))

	for col, i in st.table_columns {
		type := map_parser_data_type_to_schema_col_type(col)
		sc := schema.build_schema_column(type, col.name)
		schemas[i] = sc
	}

	schema := schema.build_schema_full(schemas)
	engine.create_table(db, st.table, schema)
}

execute :: proc(db: ^engine.DB, str: string) {
	lx := lexer.init_lexer(str)
	toks := lexer.extract_tokens(&lx)
	pr := parser.build_parser(toks)
	ast := parser.build_ast(&pr)

	switch v in ast {
	case parser.Select_Statement:
		{
			execute_select_statement(db, v)
		}
	case parser.Create_Statement:
		{
			execute_create_statement(db, v)
		}
	}
}
