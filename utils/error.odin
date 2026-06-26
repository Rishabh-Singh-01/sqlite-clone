package utils

import "core:os"

Error :: union {
	os.Error,
	Value_Mismatch_Error,
}

Value_Mismatch_Error :: struct {
	actual:   int,
	expected: int,
	msg:      string,
}
