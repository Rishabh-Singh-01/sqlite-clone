package utils

import "core:os"

Error :: union {
	os.Error,
	Not_Found_Error,
	Value_Mismatch_Error,
}

Value_Mismatch_Error :: struct {
	actual:   int,
	expected: int,
	msg:      string,
}

Not_Found_Error :: struct {
	msg: string,
}
