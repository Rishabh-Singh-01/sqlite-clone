package executor

import "../../db/engine/"
import "../../sql/lexer/"
import "../../sql/parser/"
import "core:fmt"

@(private)
execute_select_statement :: proc(db: ^engine.DB, st: parser.Select_Statement) {
	tb := engine.open_table(db, "user")
	fmt.println(tb)
	// engine.get_all(db, &tb)
}

execute :: proc(db: ^engine.DB, str: string) {
	lx := lexer.init_lexer(str)
	toks := lexer.extract_tokens(&lx)
	pr := parser.build_parser(toks)
	ast := parser.build_ast(&pr)

	switch v in ast {
	case parser.Select_Statement:
		{
			execute_select_statement(db, v)
		}
	}
}
