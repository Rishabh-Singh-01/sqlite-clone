package lexer

import "../token/"
import "core:unicode"

Lexer :: struct {
	idx: int,
	str: string,
}

init_lexer :: proc(str: string) -> Lexer {
	return Lexer{idx = 0, str = str}
}

@(private)
peek :: proc(lx: ^Lexer) -> u8 {
	return lx.str[lx.idx]
}

@(private)
advance :: proc(lx: ^Lexer) -> u8 {
	ch := lx.str[lx.idx]
	lx.idx += 1
	return ch
}

@(private)
rewind :: proc(lx: ^Lexer, num: int) {
	lx.idx -= num
}

@(private)
advance_if_matches :: proc(lx: ^Lexer, ch: u8) -> bool {
	if unicode.to_lower(rune(peek(lx))) == unicode.to_lower(rune(ch)) {
		advance(lx)
		return true
	}
	return false
}

@(private)
match_only :: proc(lx: ^Lexer, ch: u8) -> bool {
	if unicode.to_lower(rune(peek(lx))) == unicode.to_lower(rune(ch)) {
		return true
	}
	return false
}

@(private)
is_at_end :: proc(lx: Lexer) -> bool {
	return lx.idx >= len(lx.str)
}

@(private)
is_symbol :: proc(lx: ^Lexer) -> bool {
	return match_only(lx, '*') || match_only(lx, ';')
}

@(private)
skip_whitespaces :: proc(lx: ^Lexer) {
	for !is_at_end(lx^) &&
	    (advance_if_matches(lx, ' ') ||
			    advance_if_matches(lx, '\n') ||
			    advance_if_matches(lx, '\t')) {
	}
}

@(private)
// TODO: Inefficient for Similar types of words, make it better
// currently we match the keyword and then pull identifier, should be inverted
match_keyword :: proc(lx: ^Lexer, keyword: string) -> bool {
	temp_idx := 0

	end_len := len(keyword)
	for temp_idx < end_len {
		if is_at_end(lx^) {
			rewind(lx, temp_idx)
			return false
		}

		if advance_if_matches(lx, keyword[temp_idx]) {
			temp_idx += 1
		} else {
			rewind(lx, temp_idx)
			return false
		}
	}

	if is_at_end(lx^) ||
	   advance_if_matches(lx, ' ') ||
	   match_only(lx, ',') ||
	   match_only(lx, ')') ||
	   advance_if_matches(lx, '\n') {
		return true
	}

	rewind(lx, temp_idx)
	return false
}

@(private)
is_digit :: proc(lx: ^Lexer) -> bool {
	val := peek(lx)
	if val >= '0' && val <= '9' {
		return true
	}
	return false
}

@(private)
is_string :: proc(lx: ^Lexer) -> bool {
	val := peek(lx)
	if val == '\'' {
		return true
	}
	return false
}

@(private)
extract_string :: proc(lx: ^Lexer) -> string {
	assert(advance_if_matches(lx, '\'') == true, "String should start with single qoute")

	temp_idx := 0
	buf := [dynamic]u8{}

	for !is_at_end(lx^) && !advance_if_matches(lx, '\'') {
		ch := advance(lx)
		append(&buf, ch)
	}

	return string(buf[:])
}

@(private)
extract_digit :: proc(lx: ^Lexer) -> string {
	temp_idx := 0
	buf := [dynamic]u8{}

	for !is_at_end(lx^) &&
	    !match_only(lx, ' ') &&
	    !match_only(lx, ';') &&
	    !match_only(lx, ',') &&
	    !match_only(lx, '\'') &&
	    !match_only(lx, ')') &&
	    !match_only(lx, '\n') {
		ch := advance(lx)
		append(&buf, ch)
	}

	return string(buf[:])
}

@(private)
extract_literal :: proc(lx: ^Lexer) -> string {
	temp_idx := 0
	buf := [dynamic]u8{}

	for !is_at_end(lx^) &&
	    !advance_if_matches(lx, ' ') &&
	    !match_only(lx, ';') &&
	    !match_only(lx, ',') &&
	    !match_only(lx, '\'') &&
	    !match_only(lx, ')') &&
	    !match_only(lx, '\n') {
		ch := advance(lx)
		append(&buf, ch)
	}

	return string(buf[:])
}

@(private)
extract_identifier :: proc(lx: ^Lexer) -> string {
	temp_idx := 0
	buf := [dynamic]u8{}

	for !is_at_end(lx^) &&
	    !advance_if_matches(lx, ' ') &&
	    !match_only(lx, ';') &&
	    !match_only(lx, ',') &&
	    !match_only(lx, ')') &&
	    !match_only(lx, '\n') {
		ch := advance(lx)
		append(&buf, ch)
	}

	return string(buf[:])
}

@(private)
extract_token :: proc(lx: ^Lexer) -> token.Token {
	skip_whitespaces(lx)

	// Identifying EOF
	if is_at_end(lx^) {
		return token.build_token(token.Token_Type.EOF, "")
	}

	// Identifying Symbol token
	if advance_if_matches(lx, '*') {
		return token.build_token(token.Token_Type.STAR, "*")
	}
	if advance_if_matches(lx, ',') {
		return token.build_token(token.Token_Type.COMMA, ",")
	}
	if advance_if_matches(lx, ';') {
		return token.build_token(token.Token_Type.SEMICOLON, ";")
	}
	if advance_if_matches(lx, '(') {
		return token.build_token(token.Token_Type.LEFT_PAREN, "(")
	}
	if advance_if_matches(lx, ')') {
		return token.build_token(token.Token_Type.RIGHT_PAREN, ")")
	}
	if advance_if_matches(lx, '=') {
		return token.build_token(token.Token_Type.EQUAL, "=")
	}
	if advance_if_matches(lx, '<') {
		return token.build_token(token.Token_Type.LESS_THAN, "<")
	}
	if advance_if_matches(lx, '>') {
		return token.build_token(token.Token_Type.GREATER_THAN, ">")
	}

	// Identifying Keyword token
	if match_keyword(lx, "SELECT") {
		return token.build_token(token.Token_Type.SELECT, "SELECT")
	}
	if match_keyword(lx, "FROM") {
		return token.build_token(token.Token_Type.FROM, "FROM")
	}
	if match_keyword(lx, "CREATE") {
		return token.build_token(token.Token_Type.CREATE, "CREATE")
	}
	if match_keyword(lx, "TABLE") {
		return token.build_token(token.Token_Type.TABLE, "TABLE")
	}
	if match_keyword(lx, "TEXT") {
		return token.build_token(token.Token_Type.TEXT, "TEXT")
	}
	if match_keyword(lx, "INT") {
		return token.build_token(token.Token_Type.INT, "INT")
	}
	if match_keyword(lx, "INSERT") {
		return token.build_token(token.Token_Type.INSERT, "INSERT")
	}
	if match_keyword(lx, "INTO") {
		return token.build_token(token.Token_Type.INTO, "INTO")
	}
	if match_keyword(lx, "VALUES") {
		return token.build_token(token.Token_Type.VALUES, "VALUES")
	}
	if match_keyword(lx, "WHERE") {
		return token.build_token(token.Token_Type.WHERE, "WHERE")
	}

	if is_string(lx) {
		str := extract_string(lx)
		return token.build_token(token.Token_Type.STRING, str)
	}
	if is_digit(lx) {
		str := extract_digit(lx)
		return token.build_token(token.Token_Type.NUM, str)
	}

	str := extract_identifier(lx)
	return token.build_token(token.Token_Type.IDENTIFIER, str)
}

extract_tokens :: proc(lx: ^Lexer) -> [dynamic]token.Token {
	toks := [dynamic]token.Token{}
	str_len := len(lx.str)

	tok := extract_token(lx)
	for tok.type != token.Token_Type.EOF {
		append(&toks, tok)
		tok = extract_token(lx)
	}
	append(&toks, tok)

	return toks
}
