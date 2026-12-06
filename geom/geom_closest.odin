#+vet unused shadowing explicit-allocators style
package ravn_geom

import "core:math/linalg"

Voronoi_Feature_Kind :: enum u8 {
    Face,
    Edge,
    Vertex,
}

@(require_results)
closest_point_plane :: proc "contextless" (pos: [3]f32, normal: [3]f32, dist: [3]f32) -> [3]f32 {
    t := linalg.dot(normal, pos) - dist
    return pos - t * normal
}

@(require_results)
closest_point_sphere :: proc "contextless" (pos: [3]f32, center: [3]f32, rad: f32) -> [3]f32 {
    dist := linalg.length(pos - center)
    if dist <= max(1e-8, rad) {
        return pos
    }
    dir := (pos - center) / dist
    return dir * rad
}

@(require_results)
closest_point_aabb :: proc "contextless" (pos: [3]f32, min: [3]f32, max: [3]f32) -> [3]f32 {
    return {
        clamp(pos.x, min.x, max.x),
        clamp(pos.y, min.y, max.y),
        clamp(pos.z, min.z, max.z),
    }
}

@(require_results)
closest_point_segment :: proc "contextless" (pos, a, b: [3]f32) -> (point: [3]f32, t: f32) {
    ab := b - a
    t = linalg.dot(pos - a, ab) / linalg.dot(ab, ab)
    t = clamp(t, 0, 1)
    point = a + t * ab
    return point, t
}

// Segment a0:a1 vs b0:b1
@(require_results)
closest_points_between_segments :: proc "contextless" (a0, a1, b0, b1: [3]f32) -> (points: [2][3]f32, t: [2]f32) {
    d1 := a1 - a0
    d2 := b1 - b0
    r := a0 - b0
    a := linalg.length2(d1)
    e := linalg.length2(d2)
    f := linalg.dot(d2, r)

    EPS :: 1e-6

    // Check if both segments degenerate into points
    if a <= EPS && e <= EPS {
        t = 0
        return {a0, b0}, t
    }

    if a <= EPS {
        // First segment degenerates into a point
        t[0] = 0
        t[1] = clamp(f / e, 0, 1)
    } else {
        c := linalg.dot(d1, r)
        if e <= EPS {
            // Second segment degenerates into a point
            t[1] = 0
            t[0] = clamp(-c / a, 0, 1)
        } else {
            // Nondegenerate
            b := linalg.dot(d1, d2)
            denom := a * e - b * b // Always nonnegative

            if denom != 0.0 {
                t[0] = clamp((b * f - c * e) / denom, 0, 1)
            } else {
                t[0] = 0
            }
            tnom := (b * t[0] + f)

            if tnom < 0 {
                t[1] = 0
                t[0] = clamp(-c / a, 0, 1)
            } else if tnom > e {
                t[1] = 1
                t[0] = clamp((b - c) / a, 0, 1)
            } else {
                t[1] = tnom / e
            }
        }
    }

    points[0] = a0 + d1 * t[0]
    points[1] = b0 + d2 * t[1]
    return points, t
}

// Edges: 01, 02, 12
@(require_results)
closest_point_triangle :: proc "contextless" (
    pos:            [3]f32,
    tri:            [3][3]f32,
) -> (
    closest:        [3]f32,
    feature_kind:   Voronoi_Feature_Kind,
    feature_index:  i32,
) {
    v01 := tri[1] - tri[0]
    v02 := tri[2] - tri[0]

    // Vertices

    d1 := linalg.dot(v01, pos - tri[0])
    d2 := linalg.dot(v02, pos - tri[0])
    if d1 <= 0 && d2 <= 0  {
        return tri[0], .Vertex, 0
    }

    d3 := linalg.dot(v01, pos - tri[1])
    d4 := linalg.dot(v02, pos - tri[1])
    if d3 >= 0 && d4 <= d3 {
        return tri[1], .Vertex, 1
    }

    d5 := linalg.dot(v01, pos - tri[2])
    d6 := linalg.dot(v02, pos - tri[2])
    if d6 >= 0 && d5 <= d6 {
        return tri[2], .Vertex, 2
    }


    // Edges

    vc := d1 * d4 - d3 * d2
    vb := d5 * d2 - d1 * d6
    va := d3 * d6 - d5 * d4

    if vc <= 0 && d1 >= 0 && d3 <= 0 {
        v := d1 / (d1 - d3)
        return tri[0] + v * v01, .Edge, 0
    }

    if vb <= 0 && d2 >= 0 && d6 <= 0 {
        w := d2 / (d2 - d6)
        return tri[0] + w * v02, .Edge, 1
    }

    v12 := tri[2] - tri[1]
    if va <= 0 && (d4 - d3) >= 0 && (d5 - d6) >= 0 {
        w := (d4 - d3) / ((d4 - d3) + (d5 - d6))
        return tri[1] + w * v12, .Edge, 2
    }

    denom := 1.0 / (va + vb + vc)
    v := vb * denom
    w := vc * denom

    return tri[0] + v01 * v + v02 * w, .Face, 0
}
