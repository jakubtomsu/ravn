#+vet unused shadowing explicit-allocators style
package ravn_geom

import "base:intrinsics"
import "core:math/linalg"

// https://iquilezles.org/articles/distgradfunctions3d/
// https://iquilezles.org/articles/distfunctions/
// https://iquilezles.org/articles/triangledistance/

// Assumes normal has length==1.
@(require_results)
dist_plane:: proc "contextless" (pos: [3]f32, normal: [3]f32, offset: f32) -> f32 {
  return linalg.dot(pos, normal) + offset
}

@(require_results)
sq_dist_sphere :: proc "contextless" (pos: [3]f32, center: [3]f32, rad: f32) -> f32 {
    return linalg.length2(pos - center) - rad * rad
}

@(require_results)
dist_sphere:: proc "contextless" (pos: [3]f32, center: [3]f32, rad: f32) -> f32 {
    return linalg.length(pos - center) - rad
}

@(require_results)
dist_grad_sphere :: proc "contextless" (pos: [3]f32, center: [3]f32, rad: f32) -> (dist: f32, grad: [3]f32) {
    rel := pos - center
    dist = linalg.length(rel)
    grad = dist < 1e-6 ? {0, 1, 0} : rel / dist
    return dist - rad, grad
}

@(require_results)
dist_box :: proc "contextless" (pos: [3]f32, center: [3]f32, rad: [3]f32) -> f32 {
    return intrinsics.sqrt(sq_dist_box(pos, center, rad))
}

@(require_results)
sq_dist_box :: proc "contextless" (pos: [3]f32, center: [3]f32, rad: [3]f32) -> f32 {
    q := linalg.abs(pos - center) - rad
    m := max(q.x, q.y, q.z)
    return linalg.length2(linalg.max(q, 0.0)) + min(m, 0.0)
}

@(require_results)
dist_grad_box :: proc "contextless" (pos: [3]f32, center: [3]f32, rad: [3]f32) -> (dist: f32, grad: [3]f32) {
    rel := pos - center
    w := linalg.abs(rel) - rad
    g := max(w.x, w.y, w.z)
    q := linalg.max(w, 0.0)
    l := linalg.vector_length(q)
    if g > 0 {
        dist = l
        grad = q / l
        grad *= linalg.sign(rel)
    } else {
        if w.x == g { grad.x = rel.x > 0 ? 1 : -1 }
        else if w.y == g { grad.y = rel.y > 0 ? 1 : -1 }
        else if w.z == g { grad.z = rel.z > 0 ? 1 : -1 }
    }
    return dist, grad
}

@(require_results)
dist_aabb :: proc "contextless" (pos: [3]f32, min, max: [3]f32) -> f32 {
    return dist_box(pos, (min + max) * 0.5, (max - min) * 0.5)
}

@(require_results)
sq_dist_aabb :: proc "contextless" (pos: [3]f32, min, max: [3]f32) -> f32 {
    return sq_dist_box(pos, (min + max) * 0.5, (max - min) * 0.5)
}

@(require_results)
dist_grad_aabb :: proc "contextless" (pos: [3]f32, min, max: [3]f32) -> (dist: f32, grad: [3]f32) {
    return dist_grad_box(pos, (min + max) * 0.5, (max - min) * 0.5)
}

@(require_results)
sq_dist_capsule :: proc "contextless" (pos: [3]f32, p0, p1: [3]f32, rad: f32) -> f32 {
    return sq_dist_segment(pos, p0, p1) - rad * rad
}

@(require_results)
dist_capsule:: proc "contextless" (pos: [3]f32, p0, p1: [3]f32, rad: f32) -> f32 {
    return dist_segment(pos, p0, p1) - rad
}

@(require_results)
dist_segment:: proc "contextless" (pos: [3]f32, p0, p1: [3]f32) -> f32 {
    return intrinsics.sqrt(sq_dist_segment(pos, p0, p1))
}

@(require_results)
sq_dist_segment :: proc "contextless" (pos: [3]f32, p0, p1: [3]f32) -> f32 {
    pa := pos - p0
    ba := p1 - p0
    h := clamp(linalg.vector_dot(pa, ba) / linalg.vector_length2(ba), 0.0, 1.0)
    return linalg.vector_length2(pa - ba * h)
}

@(require_results)
dist_grad_segment :: proc "contextless" (pos: [3]f32,  p0, p1: [3]f32) -> (dist: f32, grad: [3]f32) {
    pa := pos - p0
    ba := p1 - p0
    h := clamp(linalg.vector_dot(pa, ba) / linalg.vector_length2(ba), 0.0, 1.0)
    q := pa - h * ba
    dist = linalg.vector_length(q)
    grad = dist > 0 ? q / dist : 0
    return dist, grad
}

@(require_results)
dist_cylinder:: proc "contextless" (pos: [3]f32, p0, p1: [3]f32, rad: f32) -> f32 {
    ba := p1 - p0
    pa := pos - p0
    len := linalg.length(ba)

    axis := len > 1e-7 ? (ba / len) : [3]f32{0, 1, 0}
    half_len := len * 0.5
    axial := linalg.dot(pa, axis)
    radial := linalg.length(pa - axis * axial)

    dx := radial - rad
    dy := abs(axial - half_len) - half_len

    outside := linalg.length([2]f32{max(dx, 0.0), max(dy, 0.0)})
    inside := min(max(dx, dy), 0.0)
    return inside + outside
}

@(require_results)
dist_triangle:: proc "contextless" (pos: [3]f32, tri: [3][3]f32) -> (dist: f32) {
    return intrinsics.sqrt(sq_dist_triangle(pos, tri))
}

@(require_results)
sq_dist_triangle :: proc "contextless" (pos: [3]f32, tri: [3][3]f32) -> f32 {
    closest, _, _ := closest_point_triangle(pos, tri)
    return linalg.length2(pos - closest)
}

@(require_results)
dist_grad_triangle :: proc "contextless" (pos: [3]f32, tri: [3][3]f32) -> (dist: f32, grad: [3]f32) {
    closest, kind, _ := closest_point_triangle(pos, tri)
    rel := pos - closest
    dist = linalg.length(rel)
    if kind == .Face {
        n := linalg.normalize0(linalg.cross(tri[1] - tri[0], tri[2] - tri[0]))
        grad = linalg.dot(n, rel) >= 0 ? n : -n
    } else {
        grad = dist > 0 ? rel / dist : 0
    }
    return dist, grad
}

@(require_results)
sq_dist_between_segments :: proc "contextless" (a0, a1, b0, b1: [3]f32) -> (dist: f32) {
    points, _ := closest_points_between_segments(a0=a0, a1=a1, b0=b0, b1=b1)
    return linalg.length2(points[0] - points[1])
}

@(require_results)
dist_between_segments :: proc "contextless" (a0, a1, b0, b1: [3]f32) -> (dist: f32) {
    return intrinsics.sqrt(sq_dist_between_segments(a0=a0, a1=a1, b0=b0, b1=b1))
}

// rot must be normalized.
@(require_results)
dist_obb :: proc "contextless" (pos: [3]f32, center, extent: [3]f32, rot: quaternion128) -> f32 {
    local_pos := linalg.quaternion128_mul_vector3(quat_inv_fast(rot), pos - center)
    return dist_box(local_pos, 0, extent)
}

// rot must be normalized.
@(require_results)
dist_grad_obb :: proc "contextless" (
    pos:    [3]f32,
    center: [3]f32,
    extent: [3]f32,
    rot:    quaternion128,
) -> (dist: f32, grad: [3]f32) {
    local_pos := linalg.quaternion128_mul_vector3(quat_inv_fast(rot), pos - center)
    dist, grad = dist_grad_box(local_pos, 0, extent)
    grad = linalg.quaternion128_mul_vector3(rot, grad)
    return dist, grad
}