package parser

import "../token/"

Insert_Statement :: struct {
	type:    Statement_Type,
	table:   string,
	columns: [dynamic]string,
	values:  [dynamic][dynamic]string,
}


@(private)
expect_into :: proc(pr: ^Parser) {
	tok := next_token(pr)
	assert(tok.type == token.Token_Type.INTO, "Expect INTO here")
}

@(private)
expect_values :: proc(pr: ^Parser) {
	tok := next_token(pr)
	assert(tok.type == token.Token_Type.VALUES, "Expect VALUES here")
}

@(private)
add_table_from_insert_st :: proc(pr: ^Parser, st: ^Insert_Statement) {
	tok := next_token(pr)
	if tok.type != token.Token_Type.IDENTIFIER {
		panic("Invalid Syntax; Got other instead of table in INSERT")
	}
	st.table = tok.lexeme
}
