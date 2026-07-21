package common

Key_RID_Pair :: struct {
	key: u32,
	rid: RID,
}

RID :: struct {
	page_id:  u32,
	slot_num: u32,
}


KV_Pair :: struct {
	key:   u32,
	value: string,
}
