package token

Token_Type :: enum {
	// Keyword
	SELECT,
	FROM,

	// Symbols
	STAR,
	SEMICOLON,

	// Literals
	STRING,

	// Others
	EOF,
	INVALID,
}

Token :: struct {
	type:   Token_Type,
	lexeme: string,
}

build_token :: proc(type: Token_Type, lexeme: string) -> Token {
	return Token{type = type, lexeme = lexeme}
}
