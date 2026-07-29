package token

Token_Type :: enum {
	// Keyword
	SELECT,
	FROM,
	CREATE,
	TABLE,
	TEXT,
	INT,
	INSERT,
	INTO,
	VALUES,

	// Symbols
	STAR,
	COMMA,
	SEMICOLON,
	LEFT_PAREN,
	RIGHT_PAREN,
	SINGLE_QUOTE,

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
