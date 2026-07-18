package schema

import "../../storage/page/"
import "../../storage/pager/"
import "./../../common/"

@(private)
get_page_header_size :: proc() -> u32 {
	return common.get_page_type_size()
}

create_new_schema_page :: proc(pg: ^pager.Pager, buf: []u8) -> page.Page {
	p := pager.get_new_page(pg)
	page.mark_page_with_type(&p, page.Page_Type.Schema)
	copy(p.data[get_page_header_size():], buf[:])
	pager.flush_page(pg, p)
	return p
}
