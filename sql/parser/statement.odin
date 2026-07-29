package parser

import "../token/"

Statement_Type :: enum {
	SELECT,
	CREATE,
	INSERT,
	INVALID,
}

@(private)
get_statement_type :: proc(pr: ^Parser) -> Statement_Type {
	tok := next_token(pr)
	if tok.type == token.Token_Type.SELECT {
		return Statement_Type.SELECT
	}
	if tok.type == token.Token_Type.CREATE {
		return Statement_Type.CREATE
	}
	if tok.type == token.Token_Type.INSERT {
		return Statement_Type.INSERT
	}
	return Statement_Type.INVALID
}

@(private)
init_statement :: proc(st_type: Statement_Type, ast: ^AST) {
	switch st_type {
	case Statement_Type.SELECT:
		{
			ast^ = Select_Statement {
				type = Statement_Type.SELECT,
				proj = [dynamic]string{},
			}
		}
	case Statement_Type.CREATE:
		{
			ast^ = Create_Statement {
				type = Statement_Type.CREATE,
			}
		}
	case Statement_Type.INSERT:
		{
			ast^ = Insert_Statement {
				type = Statement_Type.INSERT,
			}
		}
	case Statement_Type.INVALID:
		{
			panic("Statement Type Invalid")
		}
	}
}

@(private)
add_projections :: proc {
	add_proj_from_select_st,
}

@(private)
expect_from :: proc(pr: ^Parser) {
	tok := next_token(pr)
	assert(tok.type == token.Token_Type.FROM, "Expect FROM here")
}

@(private)
expect_eof :: proc(pr: ^Parser) {
	tok := next_token(pr)
	assert(tok.type == token.Token_Type.EOF, "Expect FROM here")
}

@(private)
expect_semicolon :: proc(pr: ^Parser) {
	tok := next_token(pr)
	assert(tok.type == token.Token_Type.SEMICOLON, "Expect SEMICOLON here")
}

@(private)
expect_comma :: proc(pr: ^Parser) {
	tok := next_token(pr)
	assert(tok.type == token.Token_Type.COMMA, "Expect COMMA here")
}

@(private)
add_table :: proc {
	add_table_from_select_st,
	add_table_from_create_st,
	add_table_from_insert_st,
}

@(private)
build_statement :: proc(pr: ^Parser, ast: ^AST) {
	if s, ok := &ast^.(Select_Statement); ok {
		add_projections(pr, s)
		expect_from(pr)
		add_table(pr, s)
		expect_semicolon(pr)
		expect_eof(pr)
	}
	if s, ok := &ast^.(Create_Statement); ok {
		expect_table(pr)
		add_table(pr, s)
		expect_left_paren(pr)
		for !check_right_paren(pr) {
			add_table_columns_from_create_st(pr, s)
			if !check_right_paren(pr) {
				expect_comma(pr)
			}
		}
		expect_right_paren(pr)
		expect_semicolon(pr)
		expect_eof(pr)
	}
	if s, ok := &ast^.(Insert_Statement); ok {
		expect_into(pr)
		add_table(pr, s)
		expect_left_paren(pr)
		for !check_right_paren(pr) {
			add_table_columns_from_insert_st(pr, s)
			if !check_right_paren(pr) {
				expect_comma(pr)
			}
		}
		expect_right_paren(pr)
		expect_values(pr)
		for !check_semicolon(pr) {
			val := [dynamic]string{}
			expect_left_paren(pr)
			for !check_right_paren(pr) {
				append(&val, get_values_from_insert_st(pr, s))
				if !check_right_paren(pr) {
					expect_comma(pr)
				}
			}
			expect_right_paren(pr)
			if !check_semicolon(pr) {
				expect_comma(pr)
			}
			append(&s.values, val)
		}
		expect_semicolon(pr)
		expect_eof(pr)
	}
}

@(private)
add_table_columns_from_insert_st :: proc(pr: ^Parser, st: ^Insert_Statement) {
	tok := next_token(pr)
	assert(tok.type == token.Token_Type.STRING, "Expect Table Col in insert here")
	append(&st.columns, tok.lexeme)
}

@(private)
get_values_from_insert_st :: proc(pr: ^Parser, st: ^Insert_Statement) -> string {
	tok := next_token(pr)
	assert(tok.type == token.Token_Type.STRING, "Expect Value in insert here")
	return tok.lexeme
}
