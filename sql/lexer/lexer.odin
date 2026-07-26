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
is_at_end :: proc(lx: Lexer) -> bool {
	return lx.idx >= len(lx.str)
}

@(private)
peek :: proc(lx: ^Lexer) -> u8 {
	return lx.str[lx.idx]
}

@(private)
next :: proc(lx: ^Lexer) -> u8 {
	ch := lx.str[lx.idx]
	lx.idx += 1
	return ch
}

@(private)
match_char :: proc(lx: ^Lexer, ch: u8) -> bool {
	if unicode.to_lower(rune(peek(lx))) == unicode.to_lower(rune(ch)) {
		next(lx)
		return true
	}
	return false
}

@(private)
skip_whitespaces :: proc(lx: ^Lexer) {
	for !is_at_end(lx^) && match_char(lx, ' ') {
	}
}


@(private)
rewind_lexeme :: proc(lx: ^Lexer, num: int) {
	lx.idx -= num
}

@(private)
// TODO: Inefficient for Similar types of words, make it better
match_keyword :: proc(lx: ^Lexer, keyword: string) -> bool {
	temp_idx := 0
	end_len := len(keyword)
	for temp_idx < end_len {
		if is_at_end(lx^) {
			rewind_lexeme(lx, temp_idx)
			return false
		}

		if match_char(lx, keyword[temp_idx]) {
			temp_idx += 1
		} else {
			rewind_lexeme(lx, temp_idx)
			return false
		}
	}

	if is_at_end(lx^) || match_char(lx, ' ') {
		return true
	}

	rewind_lexeme(lx, temp_idx)
	return false
}

@(private)
extract_literal :: proc(lx: ^Lexer) -> string {
	temp_idx := 0
	buf := [dynamic]u8{}

	for !(is_at_end(lx^) || match_char(lx, ' ')) {
		ch := next(lx)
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
	if match_char(lx, '*') {
		return token.build_token(token.Token_Type.STAR, "*")
	}

	// Identifying Keyword token
	if match_keyword(lx, "SELECT") {
		return token.build_token(token.Token_Type.SELECT, "SELECT")
	}
	if match_keyword(lx, "FROM") {
		return token.build_token(token.Token_Type.FROM, "FROM")
	}

	// Identifying Literal token
	str := extract_literal(lx)
	return token.build_token(token.Token_Type.STRING, str)
}

extract_tokens :: proc(lx: ^Lexer) -> [dynamic]token.Token {
	toks := [dynamic]token.Token{}
	str_len := len(lx.str)

	tok := extract_token(lx)
	for tok.type != token.Token_Type.EOF {
		append(&toks, tok)
		tok = extract_token(lx)
	}

	return toks
}
