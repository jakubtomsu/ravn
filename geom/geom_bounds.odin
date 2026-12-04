#+vet unused shadowing explicit-allocators style
package ravn_geom

import "core:math/linalg"

obb_bounds :: proc{
    obb_bounds_quat,
    obb_bounds_mat,
}

@(require_results)
obb_bounds_quat :: proc "contextless" (
    pos:    [3]f32,
    extent: [3]f32,
    rot:    quaternion128,
) -> (min, max: [3]f32) {
    return obb_bounds_mat(pos, extent, linalg.matrix3_from_quaternion_f32(rot))
}

@(require_results)
obb_bounds_mat :: proc "contextless" (
    pos:    [3]f32,
    extent: [3]f32,
    rot:    matrix[3, 3]f32,
) -> (min, max: [3]f32) {
    box_max :=
        linalg.abs(extent.x * rot[0]) +
        linalg.abs(extent.y * rot[1]) +
        linalg.abs(extent.z * rot[2])
    return pos - box_max, pos + box_max
}
