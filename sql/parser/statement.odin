package parser

import "../token/"

Statement_Type :: enum {
	SELECT,
	INVALID,
}

@(private)
get_statement_type :: proc(pr: ^Parser) -> Statement_Type {
	tok := next_token(pr)
	if tok.type == token.Token_Type.SELECT {
		return Statement_Type.SELECT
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

expect_semicolon :: proc(pr: ^Parser) {
	tok := next_token(pr)
	assert(tok.type == token.Token_Type.SEMICOLON, "Expect SEMICOLON here")
}

@(private)
add_table :: proc {
	add_table_from_select_st,
}

@(private)
build_statement :: proc(pr: ^Parser, ast: ^AST) {
	if s, ok := &ast^.(Select_Statement); ok {
		add_projections(pr, s)
		expect_from(pr)
		add_table(pr, s)
		expect_semicolon(pr)
	}
	expect_eof(pr)
}
