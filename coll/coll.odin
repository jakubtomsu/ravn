#+vet shadowing explicit-allocators
package ravn_coll

import "base:intrinsics"
import "base:runtime"
import "core:math/linalg"
import "core:log"
import "../base"
import "../geom"
import "../bvh"

MAX_ARENAS :: #config(COLLISIION_MAX_ARENAS, 64)
MAX_MESHES :: #config(COLLISIION_MAX_MESHES, 1024)
MAX_SHAPES :: #config(COLLISIION_MAX_SHAPES, 1024)
NUM_LAYERS :: #config(COLLISIION_NUM_LAYERS, 64)

BVH_EPS :: 1e-6
BVH_STACK :: 32

NO_RAD_EPS :: 0.001
PENETRATION_SOLVER_CORRECTION_FACTOR :: 0.1

Handle_Index :: u16
Handle_Gen :: u8

Handle :: base.Handle

Arena_Handle :: distinct Handle
Mesh_Handle :: distinct Handle

Layer :: u8
Layer_Mask :: [4]u64

ID :: u64

_state: ^State

State :: struct #align(4096) {
    allocator:          runtime.Allocator,
    state_allocator:    runtime.Allocator,

    arenas:             base.Static_Pool(MAX_ARENAS, Arena, Arena_Handle),
    meshes:             base.Static_Pool(MAX_MESHES, Mesh, Mesh_Handle),

    step_read:          i32,
    step_write:         i32,
    step_data:          [2]Step_State,
}

Step_State :: struct {
    delta:          f32,
    beta:           f32,
    tlas:           bvh.BVH,
    shapes:         [dynamic; MAX_SHAPES]Shape,
}

// Defines a single scope/lifetime for persistent collider data (meshes)
Arena :: struct {
    data:       []byte,
    used:       i64,
    backing:    runtime.Allocator,
}

#assert(size_of(Shape) == 64)
Shape :: struct #all_or_none #align(64) {
    using _: struct #raw_union {
        using _:    struct {
            pos:    [3]f32,
            handle: Mesh_Handle,
        },
        pos_simd:   #simd[4]f32,
    },
    using _: struct #raw_union {
        using _: struct {
            ext:    [3]f32,
            rad:    f32,
        },
        ext_simd:   #simd[4]f32,
    },
    rot:            quaternion128,

    // mass_inv:       f32,
    // ignored_layers: bit_set[0..<NUM_LAYERS],
    id:             u64,
    layer:          u8,
    kind:           Shape_Kind,
}

Shape_Kind :: enum u8 {
    Sphere,
    Aligned_Box,
    Oriented_Box,
    Capsule,
    Mesh,
}

Mesh :: struct {
    arena:          Arena_Handle,
    bounds_min:     [3]f32,
    bounds_max:     [3]f32,
    verts:          [][3]f32,
    triangles:      [][3]u16,
    blas:           bvh.BVH,
}


init :: proc(state: ^State = nil, allocator := context.allocator) {
    state := state

    if state == nil {
        state = new(State, allocator)
        state.state_allocator = allocator
    }

    _state = state
    _state.allocator = allocator
    base.pool_clear(&_state.arenas)
    base.pool_clear(&_state.meshes)

    for &step in _state.step_data {
        if !bvh.init(&step.tlas, max_prims = MAX_SHAPES, max_leaf_prims = 1, allocator = _state.allocator) {
            log.error("Failed to init TLAS BVH")
        }
    }
}

shutdown :: proc() {
    for &step in _state.step_data {
        bvh.destroy(&step.tlas)
    }

    for arena in _state.arenas.data {
        if arena.data != nil {
            delete(arena.data, arena.backing)
        }
    }

    if _state.state_allocator != {} {
        free(_state, _state.state_allocator)
    }

    _state = nil
}



///////////////////////////////////////////////////////////////////////////////////////////////////////////////
// MARK: Step
//

is_step_in_progress :: proc() -> bool {
    return _state.step_read != _state.step_write
}

get_step_state :: proc() -> ^Step_State {
    return &_state.step_data[_state.step_read]
}

begin_step :: proc(delta: f32) {
    if is_step_in_progress() {
        assert(false)
        return
    }

    _state.step_write = 1 - _state.step_write
    step := &_state.step_data[_state.step_write]

    step.delta = max(0, delta)
    step.beta = delta < 1e-8 ? 0 : PENETRATION_SOLVER_CORRECTION_FACTOR / step.delta

    clear(&step.shapes)
    step.tlas.nodes_used = 0

}

end_step :: proc() {
    if !is_step_in_progress() {
        assert(false)
        return
    }

    _state.step_read = _state.step_write
    step := &_state.step_data[_state.step_read]

    prims := make([]bvh.Primitive, len(step.shapes), context.temp_allocator)
    for shape, i in step.shapes {
        bb_min, bb_max := get_shape_aabb(shape)
        prims[i] = {
            min = bb_min - BVH_EPS,
            max = bb_max + BVH_EPS,
        }
    }

    bvh.build_binned(&step.tlas, prims, num_bins = 4)
}



///////////////////////////////////////////////////////////////////////////////////////////////////////////////
// MARK: Resources
//

@(require_results)
create_arena :: proc(
    size_in_bytes:  u64,
    allocator       := context.allocator,
    loc             := #caller_location,
) -> (result: Arena_Handle, ok: bool) #optional_ok {
    assert(_state != nil)

    handle := base.pool_find_free(_state.arenas) or_return

    arena := Arena{
        data = runtime.make_aligned([]byte, size_in_bytes, 4096, allocator = allocator, loc = loc),
        backing = allocator,
        used = 0,
    }

    if arena.data == nil {
        return {}, false
    }

    base.pool_insert(&_state.arenas, handle, arena) or_return
    return handle, true
}

destroy_arena :: proc(handle: Arena_Handle) -> bool {
    arena := get_arena(handle) or_return

    delete(arena.data, arena.backing)

    for i in 0..<MAX_MESHES {
        mesh := &_state.meshes.data[i]
        if mesh.arena == handle {
            destroy_mesh(Mesh_Handle{
                index = Handle_Index(i),
                gen = _state.meshes.gen[i],
            })
        }
    }

    return base.pool_remove(&_state.arenas, handle)
}

@(require_results)
arena_allocator :: proc(handle: Arena_Handle) -> runtime.Allocator {
    return {
        procedure = _arena_allocator_proc,
        data = rawptr(uintptr(transmute(u32)handle)),
    }
}

_arena_allocator_proc :: proc(
    allocator_data: rawptr,
    mode:           runtime.Allocator_Mode,
    size:           int,
    alignment:      int,
    old_memory:     rawptr,
    old_size:       int,
    location:       runtime.Source_Code_Location = #caller_location,
) -> ([]byte, runtime.Allocator_Error) {
    handle := transmute(Arena_Handle)u32(uintptr(allocator_data))
    arena, arena_ok := get_arena(handle)
    assert(arena_ok)
    if !arena_ok {
        return nil, .Invalid_Argument
    }

    switch mode {
    case .Alloc, .Alloc_Non_Zeroed:
        space := len(arena.data) - int(arena.used)
        if size > space {
            return nil, .Out_Of_Memory
        }

        start := uintptr(raw_data(arena.data)) + uintptr(arena.used)
        aligned_start := runtime.align_forward_uintptr(start, uintptr(alignment))

        data := transmute([]byte)runtime.Raw_Slice{
            data = rawptr(aligned_start),
            len = size,
        }

        total_allocated := i64(size) + i64(aligned_start) - i64(start)
        arena.used += total_allocated

        return data, nil

    case .Free_All:
        arena.used = 0
        return nil, nil

    case .Query_Features:
        set := (^runtime.Allocator_Mode_Set)(old_memory)
        if set != nil {
            set^ = {.Alloc, .Alloc_Non_Zeroed, .Free_All, .Query_Features}
        }
        return nil, nil

    case .Free, .Resize, .Resize_Non_Zeroed, .Query_Info:
        return nil, .Mode_Not_Implemented

    }

    return nil, .Invalid_Argument
}

@(require_results)
get_arena :: proc(handle: Arena_Handle) -> (^Arena, bool) {
    return base.pool_get(&_state.arenas, handle)
}

@(require_results)
get_mesh :: proc(handle: Mesh_Handle) -> (^Mesh, bool) {
    return base.pool_get(&_state.meshes, handle)
}

// WARNING: doesn't clone the data. You must allocate it yourself with the
// specified arena or ensure it's alive for the lifetime of this mesh.
@(require_results)
create_mesh :: proc(
    arena_handle:   Arena_Handle,
    verts:          [][3]f32,
    triangles:      [][3]u16,
) -> (result: Mesh_Handle, ok: bool) #optional_ok {
    assert(_state != nil)

    _ = get_arena(arena_handle) or_return
    handle := base.pool_find_free(_state.meshes) or_return

    allocator := arena_allocator(arena_handle)

    tri_prims := make([]bvh.Primitive, len(triangles), context.temp_allocator)
    for tri, tri_index in triangles {
        v := [3][3]f32{
            verts[tri[0]],
            verts[tri[1]],
            verts[tri[2]],
        }

        tri_prims[tri_index] = {
            min = bvh.vec_min(v[0], bvh.vec_min(v[1], v[2])) - BVH_EPS,
            max = bvh.vec_max(v[0], bvh.vec_max(v[1], v[2])) + BVH_EPS,
        }
    }

    log.debugf("Creating collision mesh with %i verts and %i tris", len(verts), len(triangles))

    mesh: Mesh = {
        arena = arena_handle,
        verts = verts,
        bounds_min = max(f32),
        bounds_max = min(f32),
        triangles = triangles,
    }

    if !bvh.init(&mesh.blas, max_prims = len(tri_prims), max_leaf_prims = 4, allocator = allocator) {
        log.error("Failed to init mesh BLAS BVH")
    }
    bvh.build_binned(&mesh.blas, tri_prims, num_bins = bvh.MAX_BINS)

    for vert in verts {
        mesh.bounds_min = linalg.min(mesh.bounds_min, vert)
        mesh.bounds_max = linalg.max(mesh.bounds_max, vert)
    }

    base.pool_insert(&_state.meshes, handle, mesh) or_return
    return handle, true
}


destroy_mesh :: proc(handle: Mesh_Handle) -> bool {
    return base.pool_remove(&_state.meshes, handle)
}



////////////////////////////////////////////////////////////////////////////////////////////////////
// MARK: Collider submission
//
// NOTE: ID 0 gets ignored by queries by default. It is recommended to use value of 0 as an invalid sentinel.
//

to_id :: proc(val: $T) -> (result: u64) where size_of(T) <= size_of(u64) {
    val := val
    intrinsics.mem_copy_non_overlapping(&result, &val, size_of(T))
    return result
}

from_id :: proc($T: typeid, id: u64) -> (result: T) where size_of(T) <= size_of(u64) {
    id := id
    intrinsics.mem_copy_non_overlapping(&result, &id, size_of(T))
    return result
}

add_sphere_shape :: proc(
    pos:            [3]f32,
    rad:            f32,
    #any_int layer: u8 = 0,
    #any_int id:    u64 = 0,
    loc             := #caller_location,
) {
    _add_shape({
        kind = .Sphere,
        pos = pos,
        rad = rad,
        ext = 0,
        rot = 1,
        handle = {},
        layer = layer,
        id = id,
    }, loc = loc)
}

add_capsule_shape :: proc(
    p0, p1:         [3]f32,
    rad:            f32,
    #any_int layer: u8 = 0,
    #any_int id:    u64 = 0,
    loc             := #caller_location,
) {
    _add_shape({
        kind = .Capsule,
        pos = p0,
        ext = p1,
        rad = rad,
        rot = 1,
        handle = {},
        layer = layer,
        id = id,
    }, loc = loc)
}

add_box_shape :: proc(
    pos:            [3]f32,
    scale:          [3]f32,
    rad:            f32 = 0.0,
    #any_int layer: u8 = 0,
    #any_int id:    u64 = 0,
    loc             := #caller_location,
) {
    _add_shape({
        kind = .Aligned_Box,
        pos = pos,
        rad = rad,
        ext = scale,
        rot = 1,
        handle = {},
        layer = layer,
        id = id,
    }, loc = loc)
}

add_oriented_box_shape :: proc(
    pos:            [3]f32,
    scale:          [3]f32,
    rot:            quaternion128,
    rad:            f32 = 0.0,
    #any_int layer: u8 = 0,
    #any_int id:    u64 = 0,
    loc             := #caller_location,
) {
    _add_shape({
        kind = .Oriented_Box,
        pos = pos,
        ext = scale,
        rad = rad,
        rot = rot,
        handle = {},
        layer = layer,
        id = id,
    }, loc = loc)
}

add_mesh_shape :: proc(
    handle:         Mesh_Handle,
    pos:            [3]f32 = 0,
    scale:          [3]f32 = 1,
    rot:            quaternion128 = 1,
    rad:            f32 = 0.0,
    #any_int layer: u8 = 0,
    #any_int id:    u64 = 0,
    loc             := #caller_location,
) {
    _, ok := get_mesh(handle)
    if !ok {
        log.error("Invalid handle:", handle, location = loc)
        return
    }
    _add_shape({
        kind = .Mesh,
        pos = pos,
        ext = scale,
        rot = rot,
        rad = rad,
        handle = handle,
        layer = layer,
        id = id,
    }, loc = loc)
}

_add_shape :: proc(shape: Shape, loc: runtime.Source_Code_Location) {
    assert(is_step_in_progress(), loc = loc)
    step := &_state.step_data[_state.step_write]
    append(&step.shapes, shape)
}



/////////////////////////////////////////////////////////////////////////////////////////////////////
// MARK: Util
//

@(require_results)
get_shape :: proc(shape: i32) -> (Shape, bool) #optional_ok {
    step := get_step_state()
    if shape < 0 || int(shape) >= len(step.shapes) {
        return {}, false
    }
    return step.shapes[shape], true
}

get_mesh_triangle :: proc(handle: Mesh_Handle, #any_int tri_index: int) -> (verts: [3][3]f32, ok: bool) #optional_ok {
    mesh := get_mesh(handle) or_return
    if tri_index < 0 || tri_index >= len(mesh.triangles) {
        return {}, false
    }

    tri := mesh.triangles[tri_index]

    return {
        mesh.verts[tri[0]],
        mesh.verts[tri[1]],
        mesh.verts[tri[2]],
    }, true
}
