package ravn_util

Rect :: struct {
    min:    [2]f32,
    max:    [2]f32,
}

@(require_results)
rect_make :: proc "contextless" (min: [2]f32, full_size: [2]f32) -> Rect {
    return {
        min = min,
        max = min + full_size,
    }
}

@(require_results)
rect_make_centered :: proc "contextless" (pos: [2]f32, half_size: [2]f32) -> Rect {
    return {pos - half_size, pos + half_size}
}

@(require_results)
rect_center :: proc "contextless" (r: Rect) -> [2]f32 {
    return (r.min + r.max) * 0.5
}

@(require_results)
rect_anchor :: proc "contextless" (r: Rect, anchor: [2]f32) -> [2]f32 {
    return {lerp(r.min.x, r.max.x, anchor.x), lerp(r.min.y, r.max.y, anchor.y)}
}

@(require_results)
rect_full_size :: #force_inline proc "contextless" (r: Rect) -> [2]f32 {
    return r.max - r.min
}

@(require_results)
rect_expand :: proc "contextless" (r: Rect, a: [2]f32) -> Rect {
    return {r.min - a, r.max + a}
}

@(require_results)
rect_scale :: proc "contextless" (r: Rect, a: [2]f32) -> Rect {
    size := rect_full_size(r) * 0.5
    center := rect_center(r)
    return {center - size * a, center + size * a}
}

@(require_results)
rect_contains_point :: proc "contextless" (r: Rect, p: [2]f32) -> bool {
    return p.x > r.min.x && p.y > r.min.y && p.x < r.max.x && p.y < r.max.y
}

@(require_results)
rect_clamp_point :: proc "contextless" (r: Rect, p: [2]f32) -> [2]f32 {
    return {clamp(p.x, r.min.x, r.max.x), clamp(p.y, r.min.y, r.max.y)}
}

@(require_results)
rect_cut_left :: proc "contextless" (r: ^Rect, a: f32) -> Rect {
    minx := r.min.x
    r.min.x = min(r.max.x, r.min.x + a)
    return {{minx, r.min.y}, {r.min.x, r.max.y}}
}

@(require_results)
rect_cut_right :: proc "contextless" (r: ^Rect, a: f32) -> Rect {
    maxx := r.max.x
    r.max.x = max(r.min.x, r.max.x - a)
    return {{r.max.x, r.min.y}, {maxx, r.max.y}}
}

@(require_results)
rect_cut_top :: proc "contextless" (r: ^Rect, a: f32) -> Rect {
    miny := r.min.y
    r.min.y = min(r.max.y, r.min.y + a)
    return {{r.min.x, miny}, {r.max.x, r.min.y}}
}

@(require_results)
rect_cut_bottom :: proc "contextless" (r: ^Rect, a: f32) -> Rect {
    maxy := r.max.y
    r.max.y = max(r.min.y, r.max.y - a)
    return {{r.min.x, r.max.y}, {r.max.x, maxy}}
}

@(require_results)
rect_split_left :: proc "contextless" (r: ^Rect, t: f32) -> Rect {
    return rect_cut_left(r, (r.max.x - r.min.x) * t)
}

@(require_results)
rect_split_right :: proc "contextless" (r: ^Rect, t: f32) -> Rect {
    return rect_cut_right(r, (r.max.x - r.min.x) * t)
}

@(require_results)
rect_split_top :: proc "contextless" (r: ^Rect, t: f32) -> Rect {
    return rect_cut_top(r, (r.max.y - r.min.y) * t)
}

@(require_results)
rect_split_bottom :: proc "contextless" (r: ^Rect, t: f32) -> Rect {
    return rect_cut_bottom(r, (r.max.y - r.min.y) * t)
}

