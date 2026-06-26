package pager

import "core:encoding/endian"

Page :: struct {
	buffer:  []u8,
	page_id: u32,
}

get_page_used_bytes :: proc(page: ^Page) -> u32 {
	return endian.unchecked_get_u32le(page.buffer[:4])
}

@(private)
init_page :: proc(buf: []u8, num: u32) -> Page {
	return Page{buffer = buf, page_id = num}
}
