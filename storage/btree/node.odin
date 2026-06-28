package btree

Internal_Node_Metadata :: struct {
	key_size: u32,
}

Internal_Node :: struct {
	keys_count: u32,
	buf:        []u8,
	metadata:   Internal_Node_Metadata,
}

RID :: struct {
	page_id:  u32,
	slot_num: u32,
}

Leaf_Node_Metadata :: struct {
	key_size: u32,
}

Leaf_Node :: struct {
	keys_count: u32,
	buf:        []u8,
	metadata:   Leaf_Node_Metadata,
}

@(private)
init_internal_node :: proc(node: ^Internal_Node, keys_count: u32, buf: []u8) {
	node.keys_count = keys_count
	node.buf = buf
	node.metadata = Internal_Node_Metadata {
		key_size = 4,
	}
}

@(private)
init_leaf_node :: proc(node: ^Leaf_Node, keys_count: u32, buf: []u8) {
	node.keys_count = keys_count
	node.buf = buf
	node.metadata = Leaf_Node_Metadata {
		key_size = 4,
	}
}


init_node :: proc {
	init_internal_node,
	init_leaf_node,
}
