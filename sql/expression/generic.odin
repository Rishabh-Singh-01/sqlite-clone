package expression

import "../token/"

Expression :: union {
	Literal_Expression,
	Column_Expression,
	Null_Expression,
	Invalid_Expression,
}

Operator :: enum {
	EQUALS,
	LESS_THAN,
	GREATER_THAN,
	INVALID,
}

Invalid_Expression :: struct {}

Null_Expression :: struct {}

Literal_Expression :: union {
	int,
	string,
	bool,
}

Column_Expression :: struct {
	name: string,
}

Binary_Expression :: struct {
	left:     Expression,
	operator: Operator,
	right:    Expression,
}

@(private)
build_literal_expression_int :: proc(v: int) -> Literal_Expression {
	return Literal_Expression(v)
}
@(private)
build_literal_expression_string :: proc(v: string) -> Literal_Expression {
	return Literal_Expression(v)
}
@(private)
build_literal_expression_bool :: proc(v: bool) -> Literal_Expression {
	return Literal_Expression(v)
}

build_literal_expression :: proc {
	build_literal_expression_int,
	build_literal_expression_string,
	build_literal_expression_bool,
}

build_null_expression :: proc() -> Null_Expression {
	return Null_Expression{}
}

build_column_expression :: proc(v: string) -> Column_Expression {
	return Column_Expression{name = v}
}

build_binary_expression :: proc(
	left: Expression,
	op: Operator,
	right: Expression,
) -> Binary_Expression {
	return Binary_Expression{left = left, operator = op, right = right}
}

get_operator :: proc(tok: token.Token) -> Operator {
	if tok.type == token.Token_Type.EQUAL {
		return Operator.EQUALS
	}
	if tok.type == token.Token_Type.LESS_THAN {
		return Operator.LESS_THAN
	}
	if tok.type == token.Token_Type.GREATER_THAN {
		return Operator.GREATER_THAN
	}
	return Operator.INVALID
}
