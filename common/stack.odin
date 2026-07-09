package common

Stack :: struct($T: typeid) {
	data: [dynamic]T,
}

push_stack :: proc(s: ^Stack($T), value: T) {
	append(&s.data, value)
}

pop_stack :: proc(s: ^Stack($T)) -> T {
	return pop(&s.data)
}

peek_stack :: proc(s: ^Stack($T)) -> T {
	return s.data[len(s.data) - 1]
}

empty_stack :: proc(s: Stack($T)) -> bool {
	return len(s.data) == 0
}

clear_stack :: proc(s: ^Stack($T)) {
	clear(&s.data)
}
