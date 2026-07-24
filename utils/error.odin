// ----- ERROR UTILITIES -----
// System error definitions.
package utils

import "core:os"

// Generic error union covering OS errors, missing items, and mismatches.
Error :: union {
	os.Error,
	Not_Found_Error,
	Value_Mismatch_Error,
}

// Error raised when an actual value does not match the expected value.
Value_Mismatch_Error :: struct {
	actual:   int,
	expected: int,
	msg:      string,
}

// Error raised when a requested resource or item is not found.
Not_Found_Error :: struct {
	msg: string,
}
