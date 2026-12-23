package ravn_util

import "base:runtime"
import "../base"

hash_type :: proc "contextless" ($T: typeid) -> u64 {
    ti := type_info_of(T)
    hash: u64 = 0x897239262388123
    _hash_type_info(&hash, ti, 0)
    return hash
}

_hash_type_info :: proc "contextless" (h: ^u64, info: ^runtime.Type_Info, depth: int) {
    MAX_LAYOUT_DEPTH :: 32

    if info == nil {
        _hash(h, 0)
        return
    }
    
    if depth >= MAX_LAYOUT_DEPTH {
        _hash(h, 0xffff_ffff) // depth-limit marker
        return
    }

    t := runtime.type_info_base(info)

    _hash(h, t.size)
    _hash(h, t.align)

    #partial switch v in t.variant {
    case ^runtime.Type_Info_Pointer:
        _hash_type_info(h, v.elem, depth+1)
    case ^runtime.Type_Info_Multi_Pointer:
        _hash_type_info(h, v.elem, depth+1)
    case ^runtime.Type_Info_Array:
        _hash(h, v.count)
        _hash_type_info(h, v.elem, depth+1)
    case ^runtime.Type_Info_Struct:
        _hash(h, v.field_count)
        for i in 0..<int(v.field_count) {
            _hash(h, v.offsets[i])
            _hash_type_info(h, v.types[i], depth+1)
        }
    case ^runtime.Type_Info_Union:
        _hash(h, v.tag_offset)
        _hash_type_info(h, v.tag_type, depth+1)
        _hash(h, len(v.variants))
        for variant in v.variants {
            _hash_type_info(h, variant, depth+1)
        }
    case ^runtime.Type_Info_Enum:
        _hash_type_info(h, v.base, depth+1)
        _hash(h, len(v.values))
        for value in v.values {
            _hash(h, value)
        }
    case ^runtime.Type_Info_Slice:
        _hash_type_info(h, v.elem, depth+1)
    case ^runtime.Type_Info_Dynamic_Array:
        _hash_type_info(h, v.elem, depth+1)
    case:
    }

    return

    _hash :: proc "contextless" (h: ^u64, #any_int x: u64) {
	    h^ = base.hash_u64(h^ + 0x9e3779b97f4a7c15 + (x << 6) + (x >> 2))
    }
}
