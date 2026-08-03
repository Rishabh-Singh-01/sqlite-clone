package parser

import "../expression/"
import "../token/"

Select_Statement :: struct {
	type:  Statement_Type,
	proj:  [dynamic]string,
	table: string,
	expr:  expression.Binary_Expression,
}

@(private)
add_proj_from_select_st :: proc(pr: ^Parser, st: ^Select_Statement) {
	tok := next_token(pr)
	for tok.type != token.Token_Type.FROM {
		if tok.type != token.Token_Type.STAR && tok.type != token.Token_Type.STRING {
			panic("Invalid Syntax; Got other instead of project in SELECT")
		}

		append(&st.proj, tok.lexeme)
		tok = next_token(pr)
	}
	rewind(pr)
}

@(private)
add_table_from_select_st :: proc(pr: ^Parser, st: ^Select_Statement) {
	tok := next_token(pr)
	if tok.type != token.Token_Type.IDENTIFIER {
		panic("Invalid Syntax; Got other instead of table in SELECT")
	}
	st.table = tok.lexeme
}
