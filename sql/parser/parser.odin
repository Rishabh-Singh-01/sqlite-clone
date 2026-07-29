package parser

import "../token/"
import "core:fmt"

Parser :: struct {
	idx:  int,
	toks: [dynamic]token.Token,
}

@(private)
next_token :: proc(pr: ^Parser) -> token.Token {
	tok := pr.toks[pr.idx]
	pr.idx += 1
	return tok
}

@(private)
peek_token :: proc(pr: ^Parser) -> token.Token {
	tok := pr.toks[pr.idx]
	return tok
}

@(private)
rewind :: proc(pr: ^Parser) {
	pr.idx -= 1
}

build_parser :: proc(toks: [dynamic]token.Token) -> Parser {
	return Parser{idx = 0, toks = toks}
}

AST :: union {
	Select_Statement,
	Create_Statement,
	Insert_Statement,
}

@(private)
init_ast :: proc() -> AST {
	return AST{}
}

build_ast :: proc(pr: ^Parser) -> AST {
	st_type := get_statement_type(pr)
	ast := init_ast()
	init_statement(st_type, &ast)
	build_statement(pr, &ast)

	return ast
}
