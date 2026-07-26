package row

import "../schema/"
import "core:math/bits"

Row_Value :: union {
	i32,
	string,
}

Row :: struct {
	_idx:  u32,
	value: []Row_Value,
}

init_row :: proc(sc: schema.Schema) -> Row {
	return Row{_idx = 0, value = make([]Row_Value, sc.column_counts)}
}

get_value_num :: proc(row: Row, idx: u32) -> i32 {
	assert(idx < u32(len(row.value)), "Invalid Get for Row Value via Index")
	return row.value[idx].(i32)
}

add_value :: proc(row: ^Row, val: Row_Value) {
	row.value[row._idx] = val
	row._idx += 1
}

destroy :: proc(row: ^Row) {
	delete(row.value)
}
