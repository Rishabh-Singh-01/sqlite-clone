// ----- STACK -----
// A generic stack used by the B+Tree insertion algorithm to track the traversal path for split propagation.
package common

Stack :: struct($T: typeid) {
	data: [dynamic]T,
}

push_stack :: proc(stack: ^Stack($T), value: T) {
	append(&stack.data, value)
}

pop_stack :: proc(stack: ^Stack($T)) -> T {
	return pop(&stack.data)
}

peek_stack :: proc(stack: ^Stack($T)) -> T {
	return stack.data[len(stack.data) - 1]
}

empty_stack :: proc(stack: Stack($T)) -> bool {
	return len(stack.data) == 0
}

clear_stack :: proc(stack: ^Stack($T)) {
	clear(&stack.data)
}
