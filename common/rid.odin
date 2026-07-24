// ----- RIDs and Key-Value Pairs -----
// Data structures representing record identifiers and key-value entries.
package common

// Key_RID_Pair maps a 32-bit key to its physical Record Identifier (RID).
Key_RID_Pair :: struct {
	key: u32,
	rid: RID,
}

// RID (Record Identifier) uniquely identifies a row by its page ID and slot number.
RID :: struct {
	page_id:  u32,
	slot_num: u32,
}

// KV_Pair represents a simple key-value association, primarily used for debugging.
KV_Pair :: struct {
	key:   u32,
	value: string,
}
