package ravn_coll

import "base:intrinsics"
import "core:math/linalg"
import "../geom"
import "../bvh"
import "../base"


// Sweep query result
Sweep :: struct {
    // Initial
    pos:        [3]f32,
    move:       [3]f32,
    rad:        f32,
    range:      f32,

    t:          f32,
    shape:      i32,
    prim:       i32,
    id:         u64,
    layer:      u8,

    end:        [3]f32, // Hit point
    normal:     [3]f32,
}

// Test query result
Test :: struct {
    // Initial
    pos:    [3]f32,
    rad:    f32,

    shape:  i32,
    prim:   i32,
    id:     u64,
    layer:  u8,
}

// Overlap query result
Overlap :: struct {
    pos:    [3]f32,
    rad:    f32,

    shapes: []i32,
}

Contact :: struct {
    normal:     [3]f32,
    separation: f32, // distance
    shape:      i32,
}


// MARK: Collide

// Immediate-mode discrete collision.
collide_sphere :: proc(
    pos:            [3]f32,
    vel:            [3]f32,
    rad:            f32,
    layers:         bit_set[0..<NUM_LAYERS] = ~{},
    max_contacts    := 8,
    max_triangles   := 32,
    allocator       := context.temp_allocator,
) -> (new_pos: [3]f32, new_vel: [3]f32, contacts: []Contact) {
    new_vel = vel

    step := get_step_state()

    contacts = find_contacts_sphere(
        pos = pos,
        rad = rad,
        max_contacts = max_contacts,
        max_triangles = max_triangles,
        layers = layers,
        allocator = allocator,
    )

    if len(contacts) == 0 {
        return pos + vel * step.delta, vel, nil
    }

    ITERS :: 2
    for _ in 0..<ITERS {
        for contact in contacts {
            normal_mass: f32 = 1.0 // / (1.0 / mass + 1.0 / shape.mass)
            // normal_vel := dot(vel - shape.vel, contact.normal)

            bias := step.beta * min(0.0, contact.separation * 0.5)
            normal_vel := -linalg.dot(new_vel, contact.normal)

            impulse := max(0, normal_vel - bias) * normal_mass

            new_vel += contact.normal * impulse
        }
    }

    new_pos = pos + new_vel * step.delta

    return new_pos, new_vel, contacts
}

// Immediate-mode continous shape-swept collision
collide_sphere_swept :: proc(
    pos:            [3]f32,
    vel:            [3]f32,
    rad:            f32,
    layers:         bit_set[0..<NUM_LAYERS] = ~{},
    max_sweeps      := 4,
) -> (new_pos: [3]f32, new_vel: [3]f32) {
    pos := pos
    vel := vel

    step := get_step_state()
    range := linalg.length(vel * step.delta)

    for _ in 0..<max_sweeps {
        pos, vel = _solve_sphere_contacts_position_based(pos, vel, rad = rad, layers = layers, allocator = context.temp_allocator)

        dir := linalg.normalize0(vel)

        if dir == 0 || range < rad*0.1 {
            pos += dir * range
            return pos, vel
        }

        sweep, sweep_hit := sweep_sphere(pos, move = dir, rad = rad*0.95, range = range, layers = layers)

        if !sweep_hit {
            pos += dir * range
            return pos, vel
        }

        pos += dir * max(sweep.t - 0.001, 0.0)
        range -= sweep.t

        vel -= sweep.normal * linalg.dot(vel, sweep.normal)

        if range <= 0.001 {
            break
        }
    }

    return pos, vel

    // Hacky
    _solve_sphere_contacts_position_based :: proc(
        pos:            [3]f32,
        vel:            [3]f32,
        rad:            f32,
        layers:         bit_set[0..<NUM_LAYERS],
        max_contacts    := 8,
        max_triangles   := 32,
        allocator       := context.temp_allocator,
    ) -> (new_pos: [3]f32, new_vel: [3]f32) {
        contacts := find_contacts_sphere(
            pos = pos,
            rad = rad,
            max_contacts = max_contacts,
            max_triangles = max_triangles,
            allocator = allocator,
            layers = layers,
        )

        new_pos = pos
        for contact in contacts {
            new_pos += contact.normal * max(0.0, -contact.separation * 0.5)
        }

        new_vel = vel + (new_pos - pos)

        return new_pos, new_vel
    }
}

@(require_results)
make_sweep :: proc(pos: [3]f32, move: [3]f32, rad: f32 = 0, range: f32 = 1) -> Sweep {
    return {
        pos = pos,
        move = move,
        rad = rad,
        range = range,
        t = range,
        shape = -1,
        prim = -1,
        id = max(u64),
        end = pos + move * range,
        normal = {0, 0, 0},
    }
}


// MARK: Sweep

// World raycast
@(require_results)
sweep_point :: proc(
    pos:            [3]f32,
    move:           [3]f32,
    range:          f32 = 1,
    layers:         bit_set[0..<NUM_LAYERS] = ~{},
    brute_force     := false,
) -> (result: Sweep, ok: bool) #no_bounds_check #optional_ok {
    result = make_sweep(pos, move, rad = 0, range = range)

    step := &_state.step_data[_state.step_read]

    inv_move := 1.0 / move
    inv_move_simd := transmute(#simd[4]f32)inv_move.xyzz
    pos_simd := transmute(#simd[4]f32)pos.xyzz

    if brute_force {
        for shape, index in step.shapes {
            if int(shape.layer) not_in layers {
                continue
            }

            result.t, result.prim = sweep_point_vs_shape(pos, move, shape, result.t) or_continue
            assert(base.is_finite_f32(result.t))
            result.shape = i32(index)
            ok = true
        }
    } else {
        for iter := bvh.iter(&step.tlas); iter.node != nil; {
            if iter.len != 0 {
                for offs in 0..<int(iter.len) {
                    index := step.tlas.indices[int(iter.first) + offs]
                    shape := step.shapes[index]
                    if int(shape.layer) not_in layers {
                        continue
                    }

                    result.t, result.prim = sweep_point_vs_shape(pos, move, shape, result.t) or_continue
                    result.shape = i32(index)
                    ok = true
                }
                bvh.iter_pop(&iter) or_break

            } else {
                child0 := transmute(bvh.Node_SIMD4)step.tlas.nodes[iter.first + 0]
                child1 := transmute(bvh.Node_SIMD4)step.tlas.nodes[iter.first + 1]
                t0 := geom.sweep_point_vs_aabb_simd_single(pos_simd, inv_move_simd, child0.min, child0.max, result.t) or_else max(f32)
                t1 := geom.sweep_point_vs_aabb_simd_single(pos_simd, inv_move_simd, child1.min, child1.max, result.t) or_else max(f32)
                bvh.iter_next(&iter, t0, t1) or_break
            }
        }
    }

    eval_sweep(&result)

    return result, ok
}


// World spherecast
@(require_results)
sweep_sphere :: proc(
    pos:            [3]f32,
    move:           [3]f32,
    rad:            f32,
    range:          f32 = 1,
    layers:         bit_set[0..<NUM_LAYERS] = ~{},
    brute_force     := false,
) -> (result: Sweep, ok: bool) #optional_ok #no_bounds_check {
    result = make_sweep(pos, move, rad = rad, range = range)

    step := &_state.step_data[_state.step_read]

    inv_move := 1.0 / move
    inv_move_simd := transmute(#simd[4]f32)inv_move.xyzz
    pos_simd := transmute(#simd[4]f32)pos.xyzz

    if brute_force {
        for shape, index in step.shapes {
            if int(shape.layer) not_in layers {
                continue
            }

            result.t, result.prim = sweep_sphere_vs_shape(pos, move, rad, shape, result.t) or_continue
            assert(base.is_finite_f32(result.t))
            result.shape = i32(index)
            ok = true
        }
    } else {
        for iter := bvh.iter(&step.tlas); iter.node != nil; {
            if iter.len != 0 {
                for offs in 0..<int(iter.len) {
                    index := step.tlas.indices[int(iter.first) + offs]
                    shape := step.shapes[index]
                    if int(shape.layer) not_in layers {
                        continue
                    }

                    result.t, result.prim = sweep_sphere_vs_shape(pos, move, rad, shape, result.t) or_continue
                    assert(base.is_finite_f32(result.t))
                    result.shape = i32(index)
                    ok = true
                }
                bvh.iter_pop(&iter) or_break

            } else {
                child0 := transmute(bvh.Node_SIMD4)step.tlas.nodes[iter.first + 0]
                child1 := transmute(bvh.Node_SIMD4)step.tlas.nodes[iter.first + 1]
                t0 := geom.sweep_point_vs_aabb_simd_single(pos_simd, inv_move_simd, child0.min - rad, child0.max + rad, result.t) or_else max(f32)
                t1 := geom.sweep_point_vs_aabb_simd_single(pos_simd, inv_move_simd, child1.min - rad, child1.max + rad, result.t) or_else max(f32)
                bvh.iter_next(&iter, t0, t1) or_break
            }
        }
    }

    eval_sweep(&result)

    return result, ok
}

eval_sweep :: proc(sweep: ^Sweep) {
    if sweep.shape == -1 {
        return
    }

    step := get_step_state()
    shape := &step.shapes[sweep.shape]

    sweep.id = shape.id
    sweep.layer = shape.layer

    sweep.end = sweep.pos + sweep.move * sweep.t
    sweep.normal = get_shape_gradient(shape^, sweep.pos, sweep.end, sweep.prim)
    assert(base.is_finite_vec(sweep.normal))
}



// MARK: Test

// Checks for any collider overlap.
@(require_results)
test_sphere :: proc(
    pos:            [3]f32,
    rad:            f32,
    layers:         bit_set[0..<NUM_LAYERS] = ~{},
    brute_force     := false,
) -> (result: Test, ok: bool) #no_bounds_check {
    result = {
        pos = pos,
        rad = rad,
        shape = -1,
        prim = -1,
    }

    step := &_state.step_data[_state.step_read]

    pos_simd := transmute(#simd[4]f32)pos.xyzz

    if brute_force {
        for shape, index in step.shapes {
            if int(shape.layer) not_in layers {
                continue
            }

            prim, overlaps := test_sphere_vs_shape(pos, rad, shape)
            if overlaps {
                result.shape = i32(index)
                result.layer = shape.layer
                result.prim = prim
                result.id = shape.id
                return result, true
            }
        }
    } else {
        for iter := bvh.iter(&step.tlas); iter.node != nil; {
            if iter.len != 0 {
                for offs in 0..<int(iter.len) {
                    index := step.tlas.indices[int(iter.first) + offs]
                    shape := step.shapes[index]
                    if int(shape.layer) not_in layers {
                        continue
                    }

                    prim, overlaps := test_sphere_vs_shape(pos, rad, shape)
                    if overlaps {
                        result.shape = i32(index)
                        result.layer = shape.layer
                        result.prim = prim
                        result.id = shape.id
                        return result, true
                    }
                }
                bvh.iter_pop(&iter) or_break

            } else {
                child0 := transmute(bvh.Node_SIMD4)step.tlas.nodes[iter.first + 0]
                child1 := transmute(bvh.Node_SIMD4)step.tlas.nodes[iter.first + 1]
                t0 := geom.test_point_vs_aabb_simd_single(pos_simd, child0.min - rad, child0.max + rad)
                t1 := geom.test_point_vs_aabb_simd_single(pos_simd, child1.min - rad, child1.max + rad)
                bvh.iter_unordered_next(&iter, t0, t1) or_break
            }
        }
    }

    return result, ok
}

// Checks for any collider overlap.
@(require_results)
test_capsule :: proc(
    p0, p1:         [3]f32,
    rad:            f32,
    layers:         bit_set[0..<NUM_LAYERS] = ~{},
    brute_force     := false,
) -> (result: Test, ok: bool) #no_bounds_check {
    result = {
        pos = p0,
        rad = rad,
        shape = -1,
        prim = -1,
    }

    step := &_state.step_data[_state.step_read]

    center := (p0 + p1) * 0.5
    extent := linalg.abs(p1 - p0) + rad
    center_simd := transmute(#simd[4]f32)center.xyzz
    extent_simd := transmute(#simd[4]f32)extent.xyzz

    if brute_force {
        for shape, index in step.shapes {
            if int(shape.layer) not_in layers {
                continue
            }

            prim, overlaps := test_capsule_vs_shape(p0, p1, rad, shape)
            if overlaps {
                result.shape = i32(index)
                result.layer = shape.layer
                result.prim = prim
                result.id = shape.id
                return result, true
            }
        }
    } else {
        for iter := bvh.iter(&step.tlas); iter.node != nil; {
            if iter.len != 0 {
                for offs in 0..<int(iter.len) {
                    index := step.tlas.indices[int(iter.first) + offs]
                    shape := step.shapes[index]
                    if int(shape.layer) not_in layers {
                        continue
                    }

                    prim, overlaps := test_capsule_vs_shape(p0, p1, rad, shape)
                    if overlaps {
                        result.shape = i32(index)
                        result.layer = shape.layer
                        result.prim = prim
                        result.id = shape.id
                        return result, true
                    }
                }
                bvh.iter_pop(&iter) or_break

            } else {
                child0 := transmute(bvh.Node_SIMD4)step.tlas.nodes[iter.first + 0]
                child1 := transmute(bvh.Node_SIMD4)step.tlas.nodes[iter.first + 1]
                t0 := geom.test_point_vs_aabb_simd_single(center_simd, child0.min - extent_simd, child0.max + extent_simd)
                t1 := geom.test_point_vs_aabb_simd_single(center_simd, child1.min - extent_simd, child1.max + extent_simd)
                bvh.iter_unordered_next(&iter, t0, t1) or_break
            }
        }
    }

    return result, ok
}



// MARK: Overlap

// Returns all overlapping colliders
@(require_results)
overlap_sphere :: proc(
    pos:            [3]f32,
    rad:            f32,
    max_overlaps    := 16,
    layers:         bit_set[0..<NUM_LAYERS] = ~{},
    allocator       := context.temp_allocator,
    brute_force     := false,
) -> (result: Overlap, ok: bool) #optional_ok #no_bounds_check {
    buf := make([]i32, max_overlaps, allocator)
    return overlap_sphere_buf(pos, rad, buf, layers, brute_force = brute_force)
}

// Returns all overlapping colliders
@(require_results)
overlap_capsule :: proc(
    p0, p1:         [3]f32,
    rad:            f32,
    max_overlaps    := 16,
    layers:         bit_set[0..<NUM_LAYERS] = ~{},
    allocator       := context.temp_allocator,
    brute_force     := false,
) -> (result: Overlap, ok: bool) #optional_ok #no_bounds_check {
    buf := make([]i32, max_overlaps, allocator)
    return overlap_capsule_buf(p0, p1, rad, buf, layers, brute_force = brute_force)
}

@(require_results)
overlap_sphere_buf :: proc(
    pos:            [3]f32,
    rad:            f32,
    shapes:         []i32,
    layers:         bit_set[0..<NUM_LAYERS] = ~{},
    brute_force     := false,
) -> (result: Overlap, ok: bool) #optional_ok #no_bounds_check {
    assert(len(shapes) > 0)
    result = {
        pos = pos,
        rad = rad,
    }

    step := &_state.step_data[_state.step_read]
    used_shapes := 0
    pos_simd := transmute(#simd[4]f32)pos.xyzz

    if brute_force {
        for shape, index in step.shapes {
            if int(shape.layer) not_in layers {
                continue
            }

            _, overlaps := test_sphere_vs_shape(pos, rad, shape)
            if overlaps {
                shapes[used_shapes] = i32(index)
                used_shapes += 1
                if int(used_shapes) >= len(shapes) {
                    break
                }
            }
        }
    } else {

        node_loop: for iter := bvh.iter(&step.tlas); iter.node != nil; {
            if iter.len != 0 {
                for offs in 0..<int(iter.len) {
                    index := step.tlas.indices[int(iter.first) + offs]
                    shape := step.shapes[index]
                    if int(shape.layer) not_in layers {
                        continue
                    }

                    _, overlaps := test_sphere_vs_shape(pos, rad, shape)
                    if overlaps {
                        shapes[used_shapes] = i32(index)
                        used_shapes += 1
                        if int(used_shapes) >= len(shapes) {
                            break node_loop
                        }
                    }
                }
                bvh.iter_pop(&iter) or_break

            } else {
                child0 := transmute(bvh.Node_SIMD4)step.tlas.nodes[iter.first + 0]
                child1 := transmute(bvh.Node_SIMD4)step.tlas.nodes[iter.first + 1]
                t0 := geom.test_point_vs_aabb_simd_single(pos_simd, child0.min - rad, child0.max + rad)
                t1 := geom.test_point_vs_aabb_simd_single(pos_simd, child1.min - rad, child1.max + rad)
                bvh.iter_unordered_next(&iter, t0, t1) or_break
            }
        }
    }

    result.shapes = shapes[:used_shapes]
    return result, used_shapes > 0
}


@(require_results)
overlap_capsule_buf :: proc(
    p0, p1:         [3]f32,
    rad:            f32,
    shapes:         []i32,
    layers:         bit_set[0..<NUM_LAYERS] = ~{},
    brute_force     := false,
) -> (result: Overlap, ok: bool) #optional_ok #no_bounds_check {
    assert(len(shapes) > 0)
    result = {
        pos = p0,
        rad = rad,
    }

    step := &_state.step_data[_state.step_read]
    used_shapes := 0
    center := (p0 + p1) * 0.5
    extent := linalg.abs(p1 - p0) + rad
    center_simd := transmute(#simd[4]f32)center.xyzz
    extent_simd := transmute(#simd[4]f32)extent.xyzz

    if brute_force {
        for shape, index in step.shapes {
            if int(shape.layer) not_in layers {
                continue
            }

            _, overlaps := test_capsule_vs_shape(p0, p1, rad, shape)
            if overlaps {
                shapes[used_shapes] = i32(index)
                used_shapes += 1
                if int(used_shapes) >= len(shapes) {
                    break
                }
            }
        }
    } else {

        node_loop: for iter := bvh.iter(&step.tlas); iter.node != nil; {
            if iter.len != 0 {
                for offs in 0..<int(iter.len) {
                    index := step.tlas.indices[int(iter.first) + offs]
                    shape := step.shapes[index]
                    if int(shape.layer) not_in layers {
                        continue
                    }

                    _, overlaps := test_capsule_vs_shape(p0, p1, rad, shape)
                    if overlaps {
                        shapes[used_shapes] = i32(index)
                        used_shapes += 1
                        if int(used_shapes) >= len(shapes) {
                            break node_loop
                        }
                    }
                }
                bvh.iter_pop(&iter) or_break

            } else {
                child0 := transmute(bvh.Node_SIMD4)step.tlas.nodes[iter.first + 0]
                child1 := transmute(bvh.Node_SIMD4)step.tlas.nodes[iter.first + 1]
                t0 := geom.test_point_vs_aabb_simd_single(center_simd, child0.min - extent_simd, child0.max + extent_simd)
                t1 := geom.test_point_vs_aabb_simd_single(center_simd, child1.min - extent_simd, child1.max + extent_simd)
                bvh.iter_unordered_next(&iter, t0, t1) or_break
            }
        }
    }

    result.shapes = shapes[:used_shapes]
    return result, used_shapes > 0
}


// MARK: Contacts

Triangle_Contact :: struct {
    verts:  [3][3]f32,
    shape:  i32,
}

@(require_results)
find_contacts_sphere :: proc(
    pos:            [3]f32,
    rad:            f32,
    max_contacts    := 8,
    max_triangles   := 32,
    layers:         bit_set[0..<NUM_LAYERS] = ~{},
    allocator       := context.temp_allocator,
    brute_force     := false,
) -> (result_contacts: []Contact) #no_bounds_check {
    contacts := make([]Contact, max_contacts, allocator)
    triangles := make([]Triangle_Contact, max_triangles, allocator)

    num_contacts, num_triangles := find_contacts_sphere_buf(
        pos = pos,
        rad = rad,
        out_contacts = contacts,
        out_triangles = triangles,
        layers = layers,
        brute_force = brute_force,
    )

    num_tri_contacts := generate_filtered_sphere_vs_triangle_contacts(
        pos = pos,
        rad = rad,
        out_contacts = contacts[num_contacts:],
        triangles = triangles[:num_triangles],
    )

    num_contacts += num_tri_contacts

    return contacts[:num_contacts]
}

// Does not filter the contacts.
@(require_results)
find_contacts_sphere_buf :: proc(
    pos:            [3]f32,
    rad:            f32,
    out_contacts:   []Contact,
    out_triangles:  []Triangle_Contact,
    layers:         bit_set[0..<NUM_LAYERS],
    brute_force     := false,
) -> (num_contacts: i32, num_triangles: i32) #no_bounds_check {
    assert(len(out_contacts) > 0)

    step := &_state.step_data[_state.step_read]
    pos_simd := transmute(#simd[4]f32)pos.xyzz

    if brute_force {

        for shape, index in step.shapes {
            if int(shape.layer) not_in layers {
                continue
            }

            num_new_contacts, num_new_triangles := find_contacts_sphere_vs_shape(
                pos = pos,
                rad = rad,
                shape = shape,
                out_contacts = out_contacts[num_contacts:],
                out_triangles = out_triangles[num_triangles:],
            )

            contacts := out_contacts[num_contacts:][:num_new_contacts]
            tris := out_triangles[num_triangles:][:num_new_triangles]
            for &c in contacts {
                c.shape = i32(index)
            }
            for &t in tris {
                t.shape = i32(index)
            }

            num_contacts += num_new_contacts
            num_triangles += num_new_triangles

            if int(num_contacts) >= len(out_contacts) || int(num_triangles) >= len(out_triangles) {
                break
            }
        }

    } else {

        node_loop: for iter := bvh.iter(&step.tlas); iter.node != nil; {
            if iter.len != 0 {
                for offs in 0..<int(iter.len) {
                    index := step.tlas.indices[int(iter.first) + offs]
                    shape := step.shapes[index]
                    if int(shape.layer) not_in layers {
                        continue
                    }

                    num_new_contacts, num_new_triangles := find_contacts_sphere_vs_shape(
                        pos = pos,
                        rad = rad,
                        shape = shape,
                        out_contacts = out_contacts[num_contacts:],
                        out_triangles = out_triangles[num_triangles:],
                    )

                    contacts := out_contacts[num_contacts:][:num_new_contacts]
                    tris := out_triangles[num_triangles:][:num_new_triangles]
                    for &c in contacts {
                        c.shape = i32(index)
                    }
                    for &t in tris {
                        t.shape = i32(index)
                    }

                    num_contacts += num_new_contacts
                    num_triangles += num_new_triangles

                    if int(num_contacts) >= len(out_contacts) || int(num_triangles) >= len(out_triangles) {
                        break node_loop
                    }
                }

                bvh.iter_pop(&iter) or_break

            } else {

                child0 := transmute(bvh.Node_SIMD4)step.tlas.nodes[iter.first + 0]
                child1 := transmute(bvh.Node_SIMD4)step.tlas.nodes[iter.first + 1]
                t0 := geom.test_point_vs_aabb_simd_single(pos_simd, child0.min - rad, child0.max + rad)
                t1 := geom.test_point_vs_aabb_simd_single(pos_simd, child1.min - rad, child1.max + rad)

                bvh.iter_unordered_next(&iter, t0, t1) or_break
            }
        }

    }

    return num_contacts, num_triangles
}

// https://www.codercorner.com/MeshContacts.pdf
@(require_results)
generate_filtered_sphere_vs_triangle_contacts :: proc(
    pos:            [3]f32,
    rad:            f32,
    out_contacts:   []Contact,
    triangles:      []Triangle_Contact,
) -> (num_contacts: i32) {
    assert(rad > 1e-6)

    Feature :: struct {
        rel:        [3]f32,
        kind:       geom.Voronoi_Feature_Kind,
        index:      u8,
    }

    Sort_Info :: struct {
        index:      i32,
        dist_sq:    f32,
    }

    sort_info := make([]Sort_Info, len(triangles), context.temp_allocator)
    features := make([]Feature, len(triangles), context.temp_allocator)

    num_tris := 0
    rad_sq := rad * rad

    for tri, i in triangles {
        closest, feature_kind, feature_index := geom.closest_point_triangle(pos, tri.verts)
        rel := pos - closest
        dist_sq := linalg.length2(rel)

        if dist_sq > rad_sq {
            continue
        }

        // Backface culling
        // if feature_kind == .Face && linalg.dot(linalg.cross(tri[1] - tri[0], tri[2] - tri[0]), rel) < 0 {
        //     continue
        // }

        features[i] = {
            index = u8(feature_index),
            kind = feature_kind,
            rel = rel,
        }

        sort_info[num_tris] = {
            index = i32(i),
            dist_sq = max(1e-6, dist_sq),
        }
        num_tris += 1
    }

    #assert(size_of(Sort_Info) == size_of(u64))
    _insertion_sort(transmute([]u64)(sort_info[:num_tris]))

    void_set: [128][3]f32
    void_len: i32

    void_loop: for sort in sort_info[:num_tris] {
        feature := features[sort.index]
        tri := triangles[sort.index]

        switch feature.kind {
        case .Face:
            // never voided

        case .Edge:
            vert0 := tri.verts[feature.index == 2 ? 1 : 0]
            vert1 := tri.verts[feature.index == 0 ? 1 : 2]
            for v in void_set[:void_len] {
                if vert0 == v || vert1 == v {
                    continue void_loop
                }
            }

        case .Vertex:
            vert := tri.verts[feature.index]
            for v in void_set[:void_len] {
                if vert == v {
                    continue void_loop
                }
            }
        }

        if int(num_contacts) >= len(out_contacts) {
            break
        }

        dist := intrinsics.sqrt(sort.dist_sq)
        out_contacts[num_contacts] = Contact{
            normal = feature.rel / dist,
            separation = dist - rad,
            shape = tri.shape,
        }

        num_contacts += 1

        vert_loop: for vert in tri.verts {
            for v in void_set[:void_len] {
                if vert == v {
                    continue vert_loop
                }
            }
            void_set[void_len] = vert
            void_len += 1
        }
    }

    return num_contacts
}

_insertion_sort :: proc "contextless" (data: $T/[]$E) #no_bounds_check {
    // Insert right-to-left into the already sorted part of the array
    for i in 1..<len(data) {
        val := data[i]
        j := i
        for ; j > 0 && data[j - 1] > val; j -= 1 {
            data[j] = data[j - 1]
        }
        data[j] = val
    }
}
