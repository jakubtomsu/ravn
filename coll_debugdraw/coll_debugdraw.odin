#+vet shadowing style explicit-allocators
package coll_debugdraw

import "core:math/linalg"
import "../bvh"
import "../coll"
import "../debugdraw"

SHAPE_COL :: debugdraw.GREEN
BLAS_COL  :: debugdraw.LIGHT_GREEN
TLAS_COL  :: debugdraw.DARK_GREEN

Options :: struct {
    layers:         bit_set[0..<coll.NUM_LAYERS],
    ignore_shapes:  bit_set[coll.Shape_Kind],
    flags:          bit_set[Option_Flag],
}

Option_Flag :: enum u8 {
    Show_TLAS,
    Show_BLAS,
    Fill,
}

draw :: proc(opts: Options, time: f32 = 0) {
    step := coll.get_step_state()
    if step == nil {
        return
    }

    if .Show_TLAS in opts.flags {
        _draw_tlas(step.tlas, {100, 180, 180, 96}, time)
    }

    for shape in step.shapes {
        if int(shape.layer) not_in opts.layers || shape.kind in opts.ignore_shapes {
            continue
        }

        col := SHAPE_COL
        fill := .Fill in opts.flags

        switch shape.kind {
        case .Sphere:
            debugdraw.sphere(shape.pos, linalg.matrix3_scale_f32(shape.rad), col=col, time=time, fill=fill)

        case .Capsule:
            p0 := shape.pos
            p1 := shape.ext
            debugdraw.capsule_line(shape.pos, shape.ext, shape.rad, col=col, time=time, fill=fill)


        case .Aligned_Box:
            debugdraw.box(shape.pos, linalg.matrix3_scale_f32(shape.ext), col=col, time=time, fill=fill)

        case .Oriented_Box:
            rot_mat := linalg.matrix3_from_quaternion_f32(shape.rot)
            debugdraw.box(shape.pos, rot_mat * linalg.matrix3_scale_f32(shape.ext), col=col, time=time, fill=fill)

        case .Mesh:
            mesh, ok := coll.get_mesh(shape.handle)
            if !ok {
                continue
            }

            rot_mat := linalg.matrix3_from_quaternion_f32(shape.rot)
            tri_col := [3][4]u8{col, col, col}

            for tri in mesh.triangles {
                v0 := shape.pos + rot_mat * (mesh.verts[tri[0]] * shape.ext)
                v1 := shape.pos + rot_mat * (mesh.verts[tri[1]] * shape.ext)
                v2 := shape.pos + rot_mat * (mesh.verts[tri[2]] * shape.ext)
                debugdraw.tri(v0, v1, v2, col = tri_col, time = time, fill = fill)
            }

            if .Show_BLAS in opts.flags {
                _draw_blas(mesh^, shape.pos, shape.ext, rot_mat, time)
            }
        }
    }
}

_draw_tlas :: proc(tree: bvh.BVH, col: [4]u8, time: f32) {
    for i in 0..<int(tree.nodes_used) {
        if i == 1 {
            continue // Unused cache-line padding slot
        }
        node := tree.nodes[i]
        debugdraw.aabb(node.min, node.max, col=col, time=time, fill=false)
    }
}

_draw_blas :: proc(
    mesh:       coll.Mesh,
    pos:        [3]f32,
    scale:      [3]f32,
    rot_mat:    matrix[3, 3]f32,
    time:       f32,
) {
    for i in 0..<int(mesh.blas.nodes_used) {
        if i == 1 {
            continue
        }
        node := mesh.blas.nodes[i]
        local_mid := (node.min + node.max) * 0.5
        local_ext := (node.max - node.min) * 0.5
        world_pos := pos + rot_mat * (local_mid * scale)
        world_mat := rot_mat * linalg.matrix3_scale_f32(local_ext * scale)
        debugdraw.box(world_pos, world_mat, col=BLAS_COL, time=time, fill=false)
    }
}

