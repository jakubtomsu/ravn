#+vet unused shadowing explicit-allocators style
package ravn_geom

import "base:intrinsics"
import "core:math/linalg"

// Overlap tests

// MARK: Point

@(require_results)
test_point_vs_aabb :: proc "contextless" (pos: [3]f32, min, max: [3]f32) -> bool {
    return  pos.x >= min.x &&
            pos.x <= max.x &&
            pos.y >= min.y &&
            pos.y <= max.y &&
            pos.z >= min.z &&
            pos.z <= max.z
}

@(require_results)
test_point_vs_aabb_simd_single :: proc "contextless" (pos: #simd[4]f32, min, _max: #simd[4]f32) -> bool {
    return 0 != intrinsics.simd_reduce_and(
        (intrinsics.simd_lanes_ge(pos, min) &
        intrinsics.simd_lanes_le(pos, _max)) |
        {0, 0, 0, max(u32)},
    )
}

@(require_results)
test_point_vs_sphere :: proc "contextless" (pos: [3]f32, center: [3]f32, rad: f32) -> bool {
    return linalg.length2(pos - center) <= rad * rad
}

@(require_results)
test_point_vs_capsule :: proc "contextless" (pos: [3]f32, p0, p1: [3]f32, rad: f32) -> bool {
    dist_sq := sq_dist_segment(pos, p0, p1)
    return dist_sq <= rad * rad
}

@(require_results)
test_point_vs_obb :: proc "contextless" (pos: [3]f32, center, extent: [3]f32, rot: quaternion128) -> bool {
    local_pos := linalg.quaternion128_mul_vector3(quat_inv_fast(rot), pos - center)
    return test_point_vs_aabb(local_pos, -extent, extent)
}



// MARK: Sphere

@(require_results)
test_sphere_vs_sphere :: proc "contextless" (pos_a: [3]f32, rad_a: f32, pos_b: [3]f32, rad_b: f32) -> bool {
    rad := rad_a + rad_b
    return linalg.length2(pos_a - pos_b) <= rad * rad
}

@(require_results)
test_sphere_vs_box :: proc "contextless" (pos: [3]f32, rad: f32, center, extent: [3]f32) -> bool {
    q := linalg.abs(pos - center) - extent
    dist_sq := linalg.vector_length2(linalg.max(q, 0.0))
    return dist_sq <= rad * rad
}

@(require_results)
test_sphere_vs_aabb :: proc "contextless" (pos: [3]f32, rad: f32, aabb_min, aabb_max: [3]f32) -> bool {
    return test_sphere_vs_box(pos, rad, center = (aabb_min + aabb_max) * 0.5, extent = (aabb_max - aabb_min) * 0.5)
}

@(require_results)
test_sphere_vs_triangle :: proc "contextless" (pos: [3]f32, rad: f32, tri: [3][3]f32) -> bool {
    dist_sq := sq_dist_triangle(pos, tri)
    return dist_sq <= rad * rad
}

@(require_results)
test_sphere_vs_obb :: proc "contextless" (
    pos:    [3]f32,
    rad:    f32,
    center: [3]f32,
    extent: [3]f32,
    rot:    quaternion128,
) -> bool {
    local_pos := linalg.quaternion128_mul_vector3(quat_inv_fast(rot), pos - center)
    return test_sphere_vs_box(local_pos, rad, 0, extent)
}



// MARK: AABB

@(require_results)
test_aabb_vs_aabb :: proc "contextless" (a_min, a_max: [3]f32, b_min, b_max: [3]f32) -> bool {
    return  a_max[0] >= b_min[0] &&
            a_min[0] <= b_max[0] &&
            a_max[1] >= b_min[1] &&
            a_min[1] <= b_max[1] &&
            a_max[2] >= b_min[2] &&
            a_min[2] <= b_max[2]
}


// MARK: Capsule

@(require_results)
test_capsule_vs_point :: proc "contextless" (p0, p1: [3]f32, rad: f32, pos: [3]f32) -> bool {
    if linalg.vector_length2(p1 - p0) <= 1e-12 {
        return test_point_vs_sphere(pos, p0, rad)
    }
    return test_point_vs_capsule(pos, p0, p1, rad)
}

@(require_results)
test_capsule_vs_plane :: proc "contextless" (p0, p1: [3]f32, rad: f32, normal: [3]f32, dist: f32) -> bool {
    n_len := linalg.vector_length(normal)
    if n_len <= 1e-6 {
        return false
    }
    d0 := linalg.vector_dot(p0, normal) - dist
    d1 := linalg.vector_dot(p1, normal) - dist
    if (d0 <= 0) != (d1 <= 0) {
        return true
    }
    return min(abs(d0), abs(d1)) <= rad * n_len
}

@(require_results)
test_capsule_vs_sphere :: proc "contextless" (p0, p1: [3]f32, rad_a: f32, pos: [3]f32, rad_b: f32) -> bool {
    dd := linalg.vector_length2(p1 - p0)
    dist_sq := dd <= 1e-8 ? linalg.vector_length2(pos - p0) : sq_dist_segment(pos, p0, p1)
    r := rad_a + rad_b
    return dist_sq <= r * r
}

@(require_results)
test_capsule_vs_capsule :: proc "contextless" (
    a0, a1:     [3]f32,
    a_rad:      f32,
    b0, b1:     [3]f32,
    b_rad:      f32,
) -> bool {
    r := a_rad + b_rad
    return dist_between_segments(a0, a1, b0, b1) <= r * r
}

@(require_results)
test_capsule_vs_triangle :: proc "contextless" (p0, p1: [3]f32, rad: f32, tri: [3][3]f32) -> bool {
    ab := tri[1] - tri[0]
    ac := tri[2] - tri[0]
    normal := linalg.vector_cross3(ab, ac)
    if linalg.vector_length2(normal) <= 1e-12 {
        rad_sq := rad * rad
        return dist_between_segments(p0, p1, tri[0], tri[1]) <= rad_sq ||
               dist_between_segments(p0, p1, tri[1], tri[2]) <= rad_sq ||
               dist_between_segments(p0, p1, tri[2], tri[0]) <= rad_sq
    }

    _, ok := sweep_sphere_vs_triangle(p0, p1 - p0, rad, tri, 1.0)
    return ok
}

@(require_results)
test_capsule_vs_aabb :: proc "contextless" (p0, p1: [3]f32, rad: f32, min, max: [3]f32) -> bool {
    if linalg.length2(p1 - p0) < 1e-8 {
        return test_sphere_vs_aabb(p0, rad, min, max)
    }
    _, hit := sweep_sphere_vs_aabb(pos = p0, move = p1 - p0, rad=rad, aabb_min=min, aabb_max=max)
    return hit
}

@(require_results)
test_capsule_vs_box :: proc "contextless" (p0, p1: [3]f32, rad: f32, center, extent: [3]f32) -> bool {
    return test_capsule_vs_aabb(p0, p1, rad, center-extent, center+extent)
}

@(require_results)
test_capsule_vs_obb :: proc "contextless" (
    p0, p1: [3]f32,
    rad:    f32,
    center: [3]f32,
    extent: [3]f32,
    rot:    quaternion128,
) -> bool {
    inv := quat_inv_fast(rot)
    local_p0 := linalg.quaternion128_mul_vector3(inv, p0 - center)
    local_p1 := linalg.quaternion128_mul_vector3(inv, p1 - center)
    return test_capsule_vs_aabb(local_p0, local_p1, rad, -extent, extent)
}
