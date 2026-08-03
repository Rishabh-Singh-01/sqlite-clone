package parser

import "../token/"
import "core:fmt"

Table_Column_Data_Type :: enum {
	INT,
	TEXT,
	INVALID,
}

Table_Column :: struct {
	name:      string,
	data_type: Table_Column_Data_Type,
}

Create_Statement :: struct {
	type:          Statement_Type,
	table:         string,
	table_columns: [dynamic]Table_Column,
}

@(private)
get_data_type :: proc(tok: token.Token) -> Table_Column_Data_Type {
	if tok.type == token.Token_Type.TEXT {
		return Table_Column_Data_Type.TEXT
	}
	if tok.type == token.Token_Type.INT {
		return Table_Column_Data_Type.INT
	}
	return Table_Column_Data_Type.INVALID
}

@(private)
expect_table :: proc(pr: ^Parser) {
	tok := next_token(pr)
	assert(tok.type == token.Token_Type.TABLE, "Expect TABLE here")
}

@(private)
expect_left_paren :: proc(pr: ^Parser) {
	tok := next_token(pr)
	assert(tok.type == token.Token_Type.LEFT_PAREN, "Expect LEFT_PAREN here")
}

@(private)
check_right_paren :: proc(pr: ^Parser) -> bool {
	tok := peek_token(pr)
	return tok.type == token.Token_Type.RIGHT_PAREN
}

@(private)
check_semicolon :: proc(pr: ^Parser) -> bool {
	tok := peek_token(pr)
	return tok.type == token.Token_Type.SEMICOLON
}

@(private)
expect_right_paren :: proc(pr: ^Parser) {
	tok := next_token(pr)
	assert(tok.type == token.Token_Type.RIGHT_PAREN, "Expect RIGHT_PAREN here")
}

@(private)
add_table_columns_from_create_st :: proc(pr: ^Parser, st: ^Create_Statement) {
	tok := next_token(pr)
	col := Table_Column{}
	assert(tok.type == token.Token_Type.IDENTIFIER, "Expect Col Name here")
	col.name = tok.lexeme
	tok = next_token(pr)
	assert(
		tok.type == token.Token_Type.INT || tok.type == token.Token_Type.TEXT,
		"Expect Col data type here",
	)
	col.data_type = get_data_type(tok)
	append(&st.table_columns, col)
}

@(private)
add_table_from_create_st :: proc(pr: ^Parser, st: ^Create_Statement) {
	tok := next_token(pr)
	if tok.type != token.Token_Type.IDENTIFIER {
		panic("Invalid Syntax; Got other instead of indentifier in CREATE")
	}
	st.table = tok.lexeme
}
