package executor

import "../../db/engine/"
import "../../db/row"
import "../../db/schema/"
import "../../sql/expression/"
import "../../sql/lexer/"
import "../../sql/parser/"
import "core:fmt"
import "core:strconv"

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
// TODO: this is hardcoded for id binary expression; later make it generic
execute_select_statement :: proc(db: ^engine.DB, st: parser.Select_Statement) {
	tb := engine.open_table(db, st.table)

	col_expr := st.expr.left
	if col_expr == nil {
		engine.get_all(db, &tb)
		return
	}

	if st.expr.operator == expression.Operator.LESS_THAN &&
	   col_expr.(expression.Column_Expression).name == "id" {
		right_expr := st.expr.right.(expression.Literal_Expression)
		if s, ok := right_expr.(int); ok {
			engine.get_by_condn(db, &tb, u32(s), proc(a_key: u32, e_key: u32) -> bool {
				return a_key < e_key
			}, proc(k: u32, key: u32) -> bool {
				return k < key
			})
		}
		return
	}
	if st.expr.operator == expression.Operator.GREATER_THAN &&
	   col_expr.(expression.Column_Expression).name == "id" {
		right_expr := st.expr.right.(expression.Literal_Expression)
		if s, ok := right_expr.(int); ok {
			engine.get_by_condn(db, &tb, u32(s), proc(a_key: u32, e_key: u32) -> bool {
				return a_key > e_key
			}, proc(k: u32, key: u32) -> bool {
				return k > key
			})
		}
		return
	}
	if st.expr.operator == expression.Operator.EQUALS &&
	   col_expr.(expression.Column_Expression).name == "id" {
		right_expr := st.expr.right.(expression.Literal_Expression)
		if s, ok := right_expr.(int); ok {
			engine.get_by_condn(db, &tb, u32(s), proc(a_key: u32, e_key: u32) -> bool {
				return a_key == e_key
			}, proc(k: u32, key: u32) -> bool {
				return k > key
			})
		}
		return
	}

	panic("Select Statement Binary Expression should use 'id' column instead")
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

@(private)
execute_insert_statement :: proc(db: ^engine.DB, st: parser.Insert_Statement) {
	tb := engine.open_table(db, st.table)
	for val in st.values {
		user_row := row.init_row(tb.sc)
		defer {
			row.destroy(&user_row)
		}
		for tb_col in tb.sc.columns {
			for st_col, i in st.columns {
				if st_col == tb_col.name {
					if tb_col.type == schema.Schema_Column_Type.Int {
						value, ok := strconv.parse_uint(val[i])
						if !ok {
							panic("Should be an int instead of str")
						}
						row.add_value(&user_row, row.Row_Value(i32(value)))
					} else if tb_col.type == schema.Schema_Column_Type.Text {
						row.add_value(&user_row, row.Row_Value(val[i]))
					} else {
						panic("Should be of valid type data")
					}
					break
				}
			}
		}
		engine.insert_row(db, &tb, user_row)
	}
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
	case parser.Insert_Statement:
		{
			execute_insert_statement(db, v)
		}
	}
}
