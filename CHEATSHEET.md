# RAVN Cheatsheet
> Generated with `build/cheatsheet`

## Packages

- [audio](#audio) - 59 procedures
- [qoa](#qoa) - 17 procedures
- [audio_wav](#audio_wav) - 5 procedures
- [base](#base) - 63 procedures
- [bvh](#bvh) - 20 procedures
- [coll](#coll) - 49 procedures
- [debugdraw](#debugdraw) - 34 procedures
- [entities](#entities) - 20 procedures
- [geom](#geom) - 68 procedures
- [gpu](#gpu) - 62 procedures
- [imgui](#imgui) - 15 procedures
- [imgui_impl_gpu](#imgui_impl_gpu) - 5 procedures
- [imgui_impl_platform](#imgui_impl_platform) - 5 procedures
- [imgui_util](#imgui_util) - 5 procedures
- [input](#input) - 24 procedures
- [platform](#platform) - 28 procedures
- [scene](#scene) - 19 procedures
- [shaderc](#shaderc) - 11 procedures
- [util](#util) - 72 procedures
- [vfs](#vfs) - 8 procedures

# AUDIO

Implements a real-time audio engine/mixer with a high-level API.

Basic usage:
- `create_resource`: loads an audio asset from file or memory
- `create_sound`: instantiates the resource as a mixed playable sound. Starts automatically and gets cleaned up once it finishes. Creation overhead is minimal.

## Procedures

### [audio.odin](audio/audio.odin)

```odin
set_state_ptr(state: ^State)
get_state_ptr() -> (state: ^State)
init(state: ^State = nil, allocator := context.allocator) -> bool
shutdown()

// Call every frame from the main thread.
update()

set_master_mixer(mixer: Generator_Proc)
set_listener(pos: [3]f32, vel: [3]f32, forw: [3]f32 = {0, 0, 1}, right: [3]f32 = {1, 0, 0})
create_resource_mono_f32(frames: []f32, frame_rate: u32) -> (result: Resource_Handle, ok: bool)
create_resource_stereo_f32(frames: [][2]f32, frame_rate: u32) -> (result: Resource_Handle, ok: bool)

// The data slice must remain valid until the resource is destroyed.
create_resource(format: Resource_Format, data: []byte, flags: bit_set[Resource_Flag] = {}, frame_rate: u32 = 0) -> (result: Resource_Handle, ok: bool)

destroy_resource(handle: Resource_Handle) -> bool
create_sound(source: Sound_Source, flags: bit_set[Sound_Flag] = {}, pitch: [2]f32 = 1.0, pan: [2]f32 = 0, volume: [2]f32 = 1, attenuation_range: [2]f32 = {0.1, 100}, lowpass: [2]f32 = 0.0, highpass: [2]f32 = 0.0, doppler_factor: f32 = 1.0, playing := true, chop: [2]f32 = {0, 1}, start_delay: f32 = 0, pos: Maybe([3]f32) = nil, vel: [3]f32 = 0, #any_int group_index: int = 0, loc := #caller_location) -> (result: Sound_Handle, ok: bool)
destroy_sound(handle: Sound_Handle) -> bool
get_sound_time(handle: Sound_Handle, unit: Unit = .Seconds) -> f32
get_sound_playing(handle: Sound_Handle) -> bool
set_sound_playing(handle: Sound_Handle, playing: bool) -> bool

// Dur determines the time (in seconds) it takes to interpolate to the new value.
set_sound_param(handle: Sound_Handle, kind: Sound_Param_Kind, value: f32, dur: f32 = 0) -> bool

set_group_sound_param(#any_int index: int, kind: Sound_Param_Kind, value: f32, dur: f32 = 0) -> bool
set_sound_transform(handle: Sound_Handle, pos: [3]f32, vel: [3]f32)
is_resource_valid(handle: Resource_Handle) -> bool
is_sound_valid(handle: Sound_Handle) -> bool
is_group_valid(#any_int index: int) -> bool
default_master_mixer(out_buf: [][2]f32, frame_rate: int)

// Approximation for tanh(x) in the range [-3, 3].
fast_tanh(x: f32) -> f32

fast_tanh_simd(x: $T/#simd[$N]f32) -> T

// Interpolated, Stereo/Mono
sample_base_signal(out_buf: [][2]f32, frame_bytes: [^]byte, frame_num: u32, format: Resource_Format, mono: bool, time: f64, delta_range: [2]f32, loop: bool, frame_range: [2]u32) -> f64

sample_qoa_signal(out_buf: [][2]f32, stream: ^QOA_Stream, data: []byte, num_channels: u32, sample_rate: u32, time: f64, delta_range: [2]f32, loop: bool, frame_range: [2]u32) -> f64
unpack_frame :: proc{unpack_frame_mono_f32, unpack_frame_mono_i16, unpack_frame_mono_u8, unpack_frame_stereo_f32, unpack_frame_stereo_i16, unpack_frame_stereo_u8}
unpack_frame_mono_u8(v: u8) -> [2]f32
unpack_frame_mono_i16(v: i16) -> [2]f32
unpack_frame_mono_f32(v: f32) -> [2]f32
unpack_frame_stereo_u8(v: [2]u8) -> [2]f32
unpack_frame_stereo_i16(v: [2]i16) -> [2]f32
unpack_frame_stereo_f32(v: [2]f32) -> [2]f32
sample_wave_signal(out_buf: [][2]f32, wave_kind: Wave_Kind, time: f64, end_time: f64, delta_range: [2]f32, frame_range: [2]u32) -> f64
sample_wave(kind: Wave_Kind, t: f32) -> f32
sample_sine_wave(t: f32) -> f32
sample_square_wave(t: f32) -> f32
sample_pulse_wave(t: f32) -> f32
sample_triangle_wave(t: f32) -> f32
sample_saw_wave(t: f32) -> f32
sample_noise_wave(t: f32) -> f32
atomic_load_components_acquire :: proc{atomic_load_components_acquire_single, atomic_load_components_acquire_vec}
atomic_load_components_acquire_single(v: ^$T) -> T
atomic_load_components_acquire_vec(v: ^$T/[$N]$V) -> (result: T)
atomic_store_components_release_vec(dst: ^$T/[$N]$V, v: T)
update_param(param: ^Param, delta: f32) -> (result: [2]f32)

// Result is in 0..1 range
linear_attenuation(x: f32, range: [2]f32) -> f32

lerp(a, b: $T, t: f32) -> T
dot(a, b: [3]f32) -> f32
cross(a, b: [3]f32) -> (c: [3]f32)
length(v: [3]f32) -> f32
normalize(v: [3]f32) -> [3]f32
move_towards :: proc{move_towards_f32, move_towards_vec3}
move_towards_f32(val: f32, target: f32, delta: f32) -> f32
move_towards_vec3(val: [3]f32, target: [3]f32, delta: f32) -> [3]f32
volume_linear_to_db(factor: f32) -> f32
volume_db_to_linear(gain: f32) -> f32

// Returns frequency in Hz for a given midi note.
note(midi_n: f32) -> f32
```

# QOA

## Procedures

### [qoa.odin](audio/qoa/qoa.odin)

```odin
lms_predict(lms: LMS) -> i32
lms_update(lms: ^LMS, sample: i32, residual: i32)
div(v: i32, scalefactor: i32) -> i32
clamp_s16(v: i32) -> i32
read_u64(buf: ^Buffer) -> u64
write_u64(buf: ^Buffer, v: u64)
pack_sample(val: f32) -> i16
unpack_sample(val: i16) -> f32
```

### [qoa_decode.odin](audio/qoa/qoa_decode.odin)

```odin
max_frame_size(desc: ^Desc) -> int
decode_info(data: []byte) -> (desc: Desc, ok: bool)
decode_frame_index(data: []byte, num_channels: u32, sample_rate: u32, frame_index: int, sample_data: []i16) -> u32
decode(data: []byte, allocator := context.allocator) -> (desc: Desc, result: []i16, ok: bool)
decode_header(buf: ^Buffer) -> (desc: Desc, ok: bool)
decode_frame(buf: ^Buffer, desc: ^Desc, sample_data: []i16) -> u32
```

### [qoa_encode.odin](audio/qoa/qoa_encode.odin)

```odin
encode(desc: ^Desc, sample_data: []i16, allocator := context.allocator) -> (result: []byte, ok: bool)
encode_header(buf: ^Buffer, num_samples: u32)
encode_frame(buf: ^Buffer, desc: ^Desc, sample_data: []i16, frame_len: int)
```

# AUDIO_WAV

## Procedures

### [wav.odin](audio/wav/wav.odin)

```odin
decode(data: []byte, allocator := context.allocator) -> (header: Header, samples: []f32, ok: bool)
decode_header(data: []byte) -> (result: Header, result_data: []byte, ok: bool)
decode_samples(format: Format_Chunk, data: []byte, allocator := context.allocator) -> (result: []f32)

// Initialize a header for writing it to a file.
init_header(header: ^Header, sample_rate: u32, num_channels: u16, sample_size: u32, sample_format: Format, data: []byte)

reinterpret_bytes($T: typeid, bytes: []byte) -> []T
```

# BASE

This is an internal package which implements common building blocks used by other packages. This is mostly datastructures and util procs.

## Procedures

### [base.odin](base/base.odin)

```odin
// Quickly checks if x is not NaN or Inf
is_finite_f32(x: f32) -> bool

is_finite_vec(v: [$N]f32) -> bool
hash_fnv64a(data: []byte, seed: u64) -> u64
hash_fnv64a(data: []byte, seed: u64) -> u64
hash_murmurhash32_mix32(x: u32) -> u32
hash_murmurhash32_mix32(x: u32) -> u32
hash_splittable64(x: u64) -> u64
hash_splittable64(x: u64) -> u64
```

### [base_bit_pool.odin](base/base_bit_pool.odin)

```odin
bit_pool_clear :: proc{dynamic_bit_pool_clear, static_bit_pool_clear}
bit_pool_find_0 :: proc{dynamic_bit_pool_find_0, static_bit_pool_find_0}
bit_pool_set_1 :: proc{dynamic_bit_pool_set_1, static_bit_pool_set_1}
bit_pool_set_0 :: proc{dynamic_bit_pool_set_0, static_bit_pool_set_0}
bit_pool_is_1 :: proc{dynamic_bit_pool_is_1, static_bit_pool_is_1}
dynamic_bit_pool_init(pool: ^Dynamic_Bit_Pool, num_bits: int, allocator := context.allocator, loc := #caller_location) -> (ok: bool)
dynamic_bit_pool_destroy(bp: ^Dynamic_Bit_Pool, allocator := context.allocator)
dynamic_bit_pool_clear(bp: ^Dynamic_Bit_Pool)
dynamic_bit_pool_find_0(bp: Dynamic_Bit_Pool) -> (index: int, ok: bool)
dynamic_bit_pool_set_1(bp: ^Dynamic_Bit_Pool, #any_int index: u64)
dynamic_bit_pool_set_0(bp: ^Dynamic_Bit_Pool, #any_int index: u64)
dynamic_bit_pool_is_1(bp: Dynamic_Bit_Pool, #any_int index: u64) -> bool
static_bit_pool_clear(bp: ^Static_Bit_Pool($N))
static_bit_pool_find_0(bp: Static_Bit_Pool($N)) -> (index: int, ok: bool)
static_bit_pool_set_1(bp: ^Static_Bit_Pool($N), #any_int index: u64)
static_bit_pool_set_0(bp: ^Static_Bit_Pool($N), #any_int index: u64)

// static_bit_pool_get
static_bit_pool_is_1(bp: Static_Bit_Pool($N), #any_int index: u64) -> bool
```

### [base_debug_id.odin](base/base_debug_id.odin)

```odin
// NOTE: A debug ID clones the name string with the *defualt allocator*. It intentionally bypasses
create_debug_id(name: string, loc: runtime.Source_Code_Location) -> Debug_ID

destroy_debug_id(id: ^Debug_ID)
format_debug_id(id: Debug_ID, allocator := context.temp_allocator) -> string
assert_id(id: Debug_ID, condition: bool, message: string = "", expr := #caller_expression(condition), loc := #caller_location)
panic_id(id: Debug_ID, message: string, loc := #caller_location)
```

### [base_pool.odin](base/base_pool.odin)

```odin
pool_clear :: proc{dynamic_pool_clear, static_pool_clear}
pool_has :: proc{dynamic_pool_has, static_pool_has}
pool_find_free :: proc{dynamic_pool_find_free, static_pool_find_free}
pool_insert :: proc{dynamic_pool_insert, static_pool_insert}
pool_set :: proc{dynamic_pool_set, static_pool_set}
pool_remove :: proc{dynamic_pool_remove, static_pool_remove}
pool_get :: proc{dynamic_pool_get, static_pool_get}
pool_iter :: proc{dynamic_pool_iter, static_pool_iter}
pool_next :: proc{dynamic_pool_next, static_pool_next}
dynamic_pool_init(pool: ^$T/Dynamic_Pool($D, $H), size: int, allocator := context.allocator, loc := #caller_location) -> bool
dynamic_pool_destroy(pool: ^$T/Dynamic_Pool($D, $H), allocator := context.allocator)
dynamic_pool_clear(pool: ^$T/Dynamic_Pool($D, $H))
dynamic_pool_has(pool: $T/Dynamic_Pool($D, $H), handle: H) -> bool
dynamic_pool_find_free(pool: $T/Dynamic_Pool($D, $H)) -> (handle: H, ok: bool)
dynamic_pool_insert(pool: ^$T/Dynamic_Pool($D, $H), handle: H, data: D) -> bool
dynamic_pool_set(pool: ^$T/Dynamic_Pool($D, $H), handle: H, data: D) -> bool
dynamic_pool_remove(pool: ^$T/Dynamic_Pool($D, $H), handle: H) -> bool
dynamic_pool_get(pool: ^$T/Dynamic_Pool($D, $H), handle: H) -> (: ^D, : bool)

// Call to initialize and destroy. Does not clear generation counters and values - garbage is fine.
static_pool_clear(pool: ^$T/Static_Pool($N, $D, $H))

static_pool_has(pool: $T/Static_Pool($N, $D, $H), handle: H) -> bool
static_pool_find_free(pool: $T/Static_Pool($N, $D, $H)) -> (handle: H, ok: bool)
static_pool_insert(pool: ^$T/Static_Pool($N, $D, $H), handle: H, data: D) -> bool
static_pool_set(pool: ^$T/Static_Pool($N, $D, $H), handle: H, data: D) -> bool
static_pool_remove(pool: ^$T/Static_Pool($N, $D, $H), handle: H) -> bool
static_pool_get(pool: ^$T/Static_Pool($N, $D, $H), handle: H) -> (: ^D, : bool)
dynamic_pool_iter(pool: ^$T/Dynamic_Pool($D, $H)) -> Dynamic_Pool_Iter(D, H)
dynamic_pool_next(iter: ^$T/Dynamic_Pool_Iter($D, $H)) -> (handle: H, data: ^D, ok: bool)
static_pool_iter(pool: ^$T/Static_Pool($N, $D, $H)) -> Static_Pool_Iter(N, D, H)
static_pool_next(iter: ^$T/Static_Pool_Iter($N, $D, $H)) -> (handle: H, data: ^D, ok: bool)
```

### [base_spsc.odin](base/base_spsc.odin)

```odin
spsc_push_elems(q: ^$T/SPSC($N, $V), vals: ..V) -> int
spsc_pop_elems(q: ^$T/SPSC($N, $V), buf: []V) -> []V
spsc_push(q: ^$T/SPSC($N, $V), val: V) -> bool
spsc_pop(q: ^$T/SPSC($N, $V)) -> (result: V, ok: bool)
```

# BVH

Implements a simple AABB Bounding Volume hierarchy. It serves as the acceleration structure for the collision engine.

Includes multiple static build modes.

Usage:
- `bvh.init()`
- `bvh.build()`
- `bvh.iter/iter_next/iter_pop()`

## Procedures

### [bvh.odin](bvh/bvh.odin)

```odin
init(bvh: ^BVH, #any_int max_prims: int, #any_int max_leaf_prims := 3, allocator := context.allocator) -> bool
destroy(bvh: ^BVH)

// Not actual BVH, contains a single huge node with all prims.
build_none(bvh: ^BVH, prims: []Primitive)

// Very fast but the result isn't a high-quality tree.
build_midpoint(bvh: ^BVH, prims: []Primitive)

// Similar to mid, spends more time selecting better split.
build_mean_sah(bvh: ^BVH, prims: []Primitive)

// Very slow, each node is O(n_prims^2).
build_sah(bvh: ^BVH, prims: []Primitive)

build_binned(bvh: ^BVH, prims: []Primitive, num_bins := 8)
build_binned(bvh: ^BVH, prims: []Primitive, num_bins := 8)
iter(bvh: ^BVH) -> Iter
iter_pop(iter: ^Iter) -> bool

// t0, t1: intersection times for the children of the current node. Use max(f32) on miss.
iter_next(iter: ^Iter, t0, t1: f32) -> bool

iter_unordered_next(iter: ^Iter, hit0, hit1: bool) -> bool
refit(bvh: ^BVH, prims: []Primitive, index := 0)

// Can be normalized by root surface area.
calc_sah(bvh: BVH, index := 0) -> f32

calc_height(bvh: BVH, index := 0) -> int
calc_leaf_depths(bvh: BVH, index := 0) -> (min_depth, max_depth: int, avg_depth: f32)
vec_min(a, b: [3]f32) -> [3]f32
vec_max(a, b: [3]f32) -> [3]f32
surface_area(min, max: [3]f32) -> f32
max_nodes_for_prims(#any_int num_prims: int) -> int
```

# COLL

Simple immediate-mode 3D collision package. Supports meshes and simple geometric primitives for colliders. This is not a traditional rigidbody physics engine.

The API lets you push colliders for a given physics sim step, and query them the next. The step state is double buffered - until you call `collision.end_step()` queries see the previous state.

You organize sim steps in two ways:
- Either always run queries along with new collider submission. The delay isn't major a problem and the result is a more stable sim compared to using the actual entity state when compared to always using the non-deterministic current entity state.
- Separate the frame into "collider submission step" which runs before the actual "update" step that performs queries. A bit more work to set up but gets rid of the double buffer latency.

Queries include:
- shape sweeps (find interection distance of a shape moving along a vector)
- shape tests (returns true if anything is overlapping the shape)
- shape overlaps (returns a slice of all overlapping shapes)

Simplified usage example:
```odin

coll.init()
defer coll.shutdown()

main_loop: for {
    coll.begin_step()

    coll.add_sphere_shape(..., id=..., layer=...)
    coll.add_mesh_shape(..., id=..., layer=...)

    coll.end_step()

    sw, sw_hit := coll.sweep_point(pos, dir*100)
    if sw_hit {
        // use sw.end, sw.shape, ...
    }
}

```

## Procedures

### [coll.odin](coll/coll.odin)

```odin
init(state: ^State = nil, allocator := context.allocator)
shutdown()
is_step_in_progress() -> bool
get_step_state() -> ^Step_State
begin_step(delta: f32)
end_step()
create_arena(size_in_bytes: u64, allocator := context.allocator, loc := #caller_location) -> (result: Arena_Handle, ok: bool)
destroy_arena(handle: Arena_Handle) -> bool
arena_allocator(handle: Arena_Handle) -> runtime.Allocator
get_arena(handle: Arena_Handle) -> (: ^Arena, : bool)
get_mesh(handle: Mesh_Handle) -> (: ^Mesh, : bool)

// WARNING: doesn't clone the data. You must allocate it yourself with the
create_mesh(arena_handle: Arena_Handle, verts: [][3]f32, triangles: [][3]u16) -> (result: Mesh_Handle, ok: bool)

destroy_mesh(handle: Mesh_Handle) -> bool
to_id(val: $T) -> (result: u64)
from_id($T: typeid, id: u64) -> (result: T)
add_sphere_shape(pos: [3]f32, rad: f32, #any_int layer: u8 = 0, #any_int id: ID = 0, loc := #caller_location)
add_capsule_shape(p0, p1: [3]f32, rad: f32, #any_int layer: u8 = 0, #any_int id: ID = 0, loc := #caller_location)
add_box_shape(pos: [3]f32, scale: [3]f32, rad: f32 = 0.0, #any_int layer: u8 = 0, #any_int id: ID = 0, loc := #caller_location)
add_oriented_box_shape(pos: [3]f32, scale: [3]f32, rot: quaternion128, rad: f32 = 0.0, #any_int layer: u8 = 0, #any_int id: ID = 0, loc := #caller_location)
add_mesh_shape(handle: Mesh_Handle, pos: [3]f32 = 0, scale: [3]f32 = 1, rot: quaternion128 = 1, rad: f32 = 0.0, #any_int layer: u8 = 0, #any_int id: ID = 0, loc := #caller_location)
get_shape(shape: i32) -> (: Shape, : bool)
get_mesh_triangle(handle: Mesh_Handle, #any_int tri_index: int) -> (verts: [3][3]f32, ok: bool)
```

### [coll_query.odin](coll/coll_query.odin)

```odin
// Immediate-mode discrete collision.
collide_sphere(pos: [3]f32, vel: [3]f32, rad: f32, layers: bit_set[0 ..< NUM_LAYERS] = ~{}, ignore: ID = max(ID), max_contacts := 8, max_triangles := 32, allocator := context.temp_allocator) -> (new_pos: [3]f32, new_vel: [3]f32, contacts: []Contact)

// Immediate-mode continous shape-swept collision
collide_sphere_swept(pos: [3]f32, vel: [3]f32, rad: f32, layers: bit_set[0 ..< NUM_LAYERS] = ~{}, ignore: ID = max(ID), max_sweeps := 4) -> (new_pos: [3]f32, new_vel: [3]f32)

make_sweep(pos: [3]f32, move: [3]f32, rad: f32 = 0, range: f32 = 1) -> Sweep

// World raycast
sweep_point(pos: [3]f32, move: [3]f32, range: f32 = 1, layers: bit_set[0 ..< NUM_LAYERS] = ~{}, ignore: ID = max(ID), brute_force := false) -> (result: Sweep, ok: bool)

// World spherecast
sweep_sphere(pos: [3]f32, move: [3]f32, rad: f32, range: f32 = 1, layers: bit_set[0 ..< NUM_LAYERS] = ~{}, ignore: ID = max(ID), brute_force := false) -> (result: Sweep, ok: bool)

eval_sweep(sweep: ^Sweep)

// Checks for any collider overlap.
test_sphere(pos: [3]f32, rad: f32, layers: bit_set[0 ..< NUM_LAYERS] = ~{}, ignore: ID = max(ID), brute_force := false) -> (result: Test, ok: bool)

// Checks for any collider overlap.
test_capsule(p0, p1: [3]f32, rad: f32, layers: bit_set[0 ..< NUM_LAYERS] = ~{}, ignore: ID = max(ID), brute_force := false) -> (result: Test, ok: bool)

// Returns all overlapping colliders
overlap_sphere(pos: [3]f32, rad: f32, max_overlaps := 16, layers: bit_set[0 ..< NUM_LAYERS] = ~{}, ignore: ID = max(ID), allocator := context.temp_allocator, brute_force := false) -> (result: Overlap, ok: bool)

// Returns all overlapping colliders
overlap_capsule(p0, p1: [3]f32, rad: f32, max_overlaps := 16, layers: bit_set[0 ..< NUM_LAYERS] = ~{}, ignore: ID = max(ID), allocator := context.temp_allocator, brute_force := false) -> (result: Overlap, ok: bool)

overlap_sphere_buf(pos: [3]f32, rad: f32, shapes: []Overlap_Shape, layers: bit_set[0 ..< NUM_LAYERS] = ~{}, ignore: u64, brute_force := false) -> (result: Overlap, ok: bool)
overlap_capsule_buf(p0, p1: [3]f32, rad: f32, shapes: []Overlap_Shape, layers: bit_set[0 ..< NUM_LAYERS] = ~{}, ignore: u64, brute_force := false) -> (result: Overlap, ok: bool)
find_contacts_sphere(pos: [3]f32, rad: f32, max_contacts := 8, max_triangles := 32, layers: bit_set[0 ..< NUM_LAYERS] = ~{}, ignore: ID = max(ID), allocator := context.temp_allocator, brute_force := false) -> (result_contacts: []Contact)

// Does not filter the contacts.
find_contacts_sphere_buf(pos: [3]f32, rad: f32, out_contacts: []Contact, out_triangles: []Triangle_Contact, layers: bit_set[0 ..< NUM_LAYERS], ignore: u64, brute_force := false) -> (num_contacts: i32, num_triangles: i32)

// https://www.codercorner.com/MeshContacts.pdf
generate_filtered_sphere_vs_triangle_contacts(pos: [3]f32, rad: f32, out_contacts: []Contact, triangles: []Triangle_Contact) -> (num_contacts: i32)
```

### [coll_shape.odin](coll/coll_shape.odin)

```odin
sweep_point_vs_shape(pos: [3]f32, move: [3]f32, shape: Shape, range: f32) -> (t: f32, prim: i32, ok: bool)
sweep_sphere_vs_shape(pos: [3]f32, move: [3]f32, rad: f32, shape: Shape, range: f32) -> (t: f32, prim: i32, ok: bool)
sweep_point_vs_mesh_local(pos: [3]f32, move: [3]f32, handle: Mesh_Handle, range: f32 = 1) -> (t: f32, prim: i32, ok: bool)
find_contacts_sphere_vs_shape(pos: [3]f32, rad: f32, shape: Shape, out_contacts: []Contact, out_triangles: []Triangle_Contact) -> (num_contacts: i32, num_triangles: i32)
sweep_sphere_vs_mesh_local(pos: [3]f32, move: [3]f32, rad: f32, handle: Mesh_Handle, scale: [3]f32 = 1, range: f32 = 1) -> (t: f32, prim: i32, ok: bool)
test_sphere_vs_mesh_local(pos: [3]f32, rad: f32, handle: Mesh_Handle, scale: [3]f32 = 1) -> (: i32, : bool)
test_capsule_vs_mesh_local(p0, p1: [3]f32, rad: f32, handle: Mesh_Handle, scale: [3]f32 = 1) -> (: i32, : bool)
find_potential_contact_triangles_sphere_vs_mesh_local(pos: [3]f32, rad: f32, handle: Mesh_Handle, scale: [3]f32 = 1, out_triangles: []Triangle_Contact) -> (num_triangles: i32)
test_sphere_vs_shape(pos: [3]f32, rad: f32, shape: Shape) -> (prim: i32, ok: bool)
test_capsule_vs_shape(p0, p1: [3]f32, rad: f32, shape: Shape) -> (prim: i32, ok: bool)
get_shape_aabb(shape: Shape) -> (bb_min, bb_max: [3]f32)
get_shape_gradient(shape: Shape, query_origin_pos: [3]f32, hit: [3]f32, prim: i32) -> (result: [3]f32)
```

# DEBUGDRAW

Package for quick debug/visualization rendering. Limited to a fixed set of line (wire) and solid shapes.

It is not recommended to use for actual product graphics.

## Procedures

### [debugdraw.odin](debugdraw/debugdraw.odin)

```odin
init(state: ^State = nil, target_color: gpu.Resource_Handle = gpu.SWAPCHAIN_HANDLE, target_depth: gpu.Resource_Handle = {}, depth_comparison: gpu.Comparison_Op = .Always, depth_write := false, line_cap := 1024 * 16, tri_cap := 1024 * 16, shape_buffer_caps := DEFAULT_SHAPE_BUFFER_CAPS, allocator := context.allocator) -> bool
shutdown()
render_pass(camera_proj: matrix[4, 4]f32, delta: f32, color_clear_mode: gpu.Clear_Mode = .Keep, color_clear_val: [4]f32 = 0, depth_clear_mode: gpu.Clear_Mode = .Keep, depth_clear_val: f32 = 1)
upload_frame(camera_proj: matrix[4, 4]f32, delta: f32)
render_frame()
draw_vert_buffer(buf: $T/Buffer($E))
draw_inst_buffer(buf: $T/Buffer($E), vert_num: int, vert_offset: int)
buffer_init(buf: ^$T/Buffer($E), cap: int, allocator := context.allocator)
buffer_destroy(buf: ^$T/Buffer($E), allocator := context.allocator)
buffer_push(buf: ^$T/Buffer($E), data: E, time: f32)
buffer_flush(buf: ^$T/Buffer($E), delta: f32)
upload_buffers_make(allocator := context.temp_allocator) -> (result: Upload_Buffers)
upload_buffers_push(upload: ^Upload_Buffers, buf: ^$T/Buffer($E), elem_verts: u32 = 1)
```

### [debugdraw_3d.odin](debugdraw/debugdraw_3d.odin)

```odin
line(pos0: [3]f32, pos1: [3]f32, col: [2][4]u8 = WHITE, time: f32 = 0)
tri(pos0: [3]f32, pos1: [3]f32, pos2: [3]f32, col: [3][4]u8 = WHITE, time: f32 = 0, fill := false)
box(pos: [3]f32, mat: matrix[3, 3]f32 = 1, col := WHITE, time: f32 = 0, fill := false)
circle(pos: [3]f32, mat: matrix[3, 3]f32 = 1, col := WHITE, time: f32 = 0, fill := false)
sphere(pos: [3]f32, mat: matrix[3, 3]f32 = 1, col := WHITE, time: f32 = 0, fill := false)
hemisphere(pos: [3]f32, mat: matrix[3, 3]f32 = 1, col := WHITE, time: f32 = 0, fill := false)
cone(pos: [3]f32, mat: matrix[3, 3]f32 = 1, col := WHITE, time: f32 = 0, fill := false)
cylinder(pos: [3]f32, mat: matrix[3, 3]f32 = 1, col := WHITE, time: f32 = 0, fill := false)
basis(pos: [3]f32, mat: matrix[3, 3]f32 = 1, time: f32 = 0, fill := false)
aabb(min: [3]f32, max: [3]f32, col := WHITE, time: f32 = 0, fill := false)
box_line(pos0: [3]f32, pos1: [3]f32, rad: f32, col: [4]u8 = WHITE, time: f32 = 0, fill := true)
cylinder_line(pos0: [3]f32, pos1: [3]f32, rad: f32, col: [4]u8 = WHITE, time: f32 = 0, fill := true)
capsule_line(pos0: [3]f32, pos1: [3]f32, rad: f32, col: [4]u8 = WHITE, time: f32 = 0, fill := true)
cone_line(pos0: [3]f32, pos1: [3]f32, rad: f32, col: [4]u8 = WHITE, time: f32 = 0, fill := true)
arrow(pos0: [3]f32, pos1: [3]f32, rad: f32 = 0.1, col: [4]u8 = WHITE, time: f32 = 0, fill := true)
grid(pos: [3]f32 = 0, axis_a: [3]f32 = {1, 0, 0}, axis_b: [3]f32 = {0, 0, 1}, col: [2][4]u8 = {WHITE, LIGHT_GRAY}, segments: [2]i32 = 5, time: f32 = 0)

// Y is "forward"
calc_line_mat(dir: [3]f32, rad: [2]f32) -> (result: matrix[3, 3]f32)

shape(kind: Shape_Kind, pos: [3]f32, mat: matrix[3, 3]f32 = 1, col: [4]u8 = WHITE, time: f32 = 0)
make_shape_inst(pos: [3]f32, mat: matrix[3, 3]f32, col: [4]u8) -> Shape_Instance
```

### [debugdraw_color.odin](debugdraw/debugdraw_color.odin)

```odin
pack_color(col: [4]f32) -> [4]u8
fade_color(col: [4]u8, alpha: f32) -> [4]u8
```

# ENTITIES

Simple entity container focused on flexibility.

Entity type is a union of structs (variants). The container manages a separate free-list-based pool for each entity variant.

Allocates once at init

Entities can be iterated by types or by subtypes (components).

Example:
```odin
import "ravn/entities"

Shared_Component :: struct {
    pos:    [3]f32,
    rot:    quaternion128,
    scale:  [3]f32,
}

Foo :: struct {
    using base:     entities.Base,
    using shared:   Shared_Component,
    timer:          f32,
}

Bar :: struct {
    using base: entities.Base,
    using shared:   Shared_Component,
    health:     i16,
}

Entity :: union{ Foo, Bar, }
Component :: union { entities.Base, Shared_Component, }

ents := entities.Entities(Entity, Component)

```

## Procedures

### [entities.odin](entities/entities.odin)

```odin
// TODO: we cannot do caps: [UNION_LEN(Variant_Union)] due to a compiler bug.
init(ents: ^$Ents/Entities($Variant_Union, $Subtype_Union), default_cap: int = 4096, caps: []int = nil, allocator := context.allocator)

// Frees buffers and zeroes the entire container
shutdown(ents: ^$Ents/Entities($Variant_Union, $Subtype_Union))

clear(ents: ^$Ents/Entities($Variant_Union, $Subtype_Union))
clone(src: ^$Ents/Entities($Variant_Union, $Subtype_Union), allocator := context.allocator) -> (result: Ents)

// Creates an entity. Returns null handle and false if an empty slot couldn't be found.
create :: proc{create_union, create_variant}

// Creates entity from a dynamic union.
create_union(ents: ^$Ents/Entities($Variant_Union, $Subtype_Union), var: Variant_Union) -> (result: Handle, ok: bool)

// Creates an entity from a statically typed entity value.
create_variant(ents: ^$Ents/Entities($Variant_Union, $Subtype_Union), var: $Var) -> (result: Handle, ok: bool)

// Immediately destroys an entity. Returns false if doesn't exist.
destroy(ents: ^$Ents/Entities($Variant_Union, $Subtype_Union), handle: Handle) -> bool

// Looks up a generic entity using a handle handle. Returns nil if the entity doesn't exist.
get(ents: ^$Ents/Entities($Variant_Union, $Subtype_Union), handle: Handle) -> (result: Entity_Ptr(Variant_Union), ok: bool)

// Utility for looking up an entity of a specific variant using a handle. Returns nil if the entity is a different variant or doesn't exist.
get_var(ents: ^$Ents/Entities($Variant_Union, $Subtype_Union), handle: Handle, $Var: typeid) -> (result: ^Var, ok: bool)

// Looks up an entity sub-component using a handle. Returns nil if the entity doesn't have the component or doesn't exist.
get_sub(ents: ^$Ents/Entities($Variant_Union, $Subtype_Union), handle: Handle, $Sub: typeid) -> (result: ^Sub, ok: bool)

get_values(ents: $Ents/Entities($Variant_Union, $Subtype_Union), $Var: typeid) -> []Var
get_buffer(ents: ^$Ents/Entities($Variant_Union, $Subtype_Union), variant: Handle_Variant) -> (: ^Buffer, : bool)
get_entity_base(ents: $Ents/Entities($Variant_Union, $Subtype_Union), buf: Buffer, handle: Handle) -> (: ^Base, : bool)
begin :: proc{begin_var, begin_sub}
next :: proc{next_var, next_sub}
begin_var(ents: ^$Ents/Entities($Variant_Union, $Subtype_Union), $Var: typeid) -> (it: Iter_Variant(Var))
next_var(it: ^Iter_Variant($Var)) -> (ok: bool)
begin_sub(ents: ^$Ents/Entities($Variant_Union, $Subtype_Union), $Sub: typeid) -> (result: Iter_Subtype(Variant_Union, Subtype_Union, Sub))
next_sub(it: ^Iter_Subtype($Variant_Union, $Subtype_Union, $Sub)) -> (ok: bool)
```

# GEOM

Implements common 3D geometry routines for basic solid shapes:
- sweeps (intersections/time of impact)
- overlap tests
- distance evaluation

Based on Real-Time Collision Detection book

https://gist.github.com/jakubtomsu/2acd84731d3c2613c91e40c2e064ffe6

## Procedures

### [geom_bounds.odin](geom/geom_bounds.odin)

```odin
obb_bounds :: proc{obb_bounds_quat, obb_bounds_mat}
obb_bounds_quat(pos: [3]f32, extent: [3]f32, rot: quaternion128) -> (min, max: [3]f32)
obb_bounds_mat(pos: [3]f32, extent: [3]f32, rot: matrix[3, 3]f32) -> (min, max: [3]f32)
```

### [geom_closest.odin](geom/geom_closest.odin)

```odin
closest_point_plane(pos: [3]f32, normal: [3]f32, dist: [3]f32) -> [3]f32
closest_point_sphere(pos: [3]f32, center: [3]f32, rad: f32) -> [3]f32
closest_point_aabb(pos: [3]f32, min: [3]f32, max: [3]f32) -> [3]f32
closest_point_segment(pos, a, b: [3]f32) -> (point: [3]f32, t: f32)

// Segment a0:a1 vs b0:b1
closest_points_between_segments(a0, a1, b0, b1: [3]f32) -> (points: [2][3]f32, t: [2]f32)

// Edges: 01, 02, 12
closest_point_triangle(pos: [3]f32, tri: [3][3]f32) -> (closest: [3]f32, feature_kind: Voronoi_Feature_Kind, feature_index: i32)
```

### [geom_dist.odin](geom/geom_dist.odin)

```odin
// Assumes normal has length==1.
dist_plane(pos: [3]f32, normal: [3]f32, offset: f32) -> f32

sq_dist_sphere(pos: [3]f32, center: [3]f32, rad: f32) -> f32
dist_sphere(pos: [3]f32, center: [3]f32, rad: f32) -> f32
dist_grad_sphere(pos: [3]f32, center: [3]f32, rad: f32) -> (dist: f32, grad: [3]f32)
dist_box(pos: [3]f32, center: [3]f32, rad: [3]f32) -> f32
dist_grad_box(pos: [3]f32, center: [3]f32, rad: [3]f32) -> (dist: f32, grad: [3]f32)
dist_aabb(pos: [3]f32, min, max: [3]f32) -> f32
dist_grad_aabb(pos: [3]f32, min, max: [3]f32) -> (dist: f32, grad: [3]f32)
sq_dist_capsule(pos: [3]f32, p0, p1: [3]f32, rad: f32) -> f32
dist_capsule(pos: [3]f32, p0, p1: [3]f32, rad: f32) -> f32
dist_segment(pos: [3]f32, p0, p1: [3]f32) -> f32
sq_dist_segment(pos: [3]f32, p0, p1: [3]f32) -> f32
dist_grad_segment(pos: [3]f32, p0, p1: [3]f32) -> (dist: f32, grad: [3]f32)
dist_cylinder(pos: [3]f32, p0, p1: [3]f32, rad: f32) -> f32
dist_triangle(pos: [3]f32, tri: [3][3]f32) -> (dist: f32)
sq_dist_triangle(pos: [3]f32, tri: [3][3]f32) -> f32
dist_grad_triangle(pos: [3]f32, tri: [3][3]f32) -> (dist: f32, grad: [3]f32)
sq_dist_between_segments(a0, a1, b0, b1: [3]f32) -> (dist: f32)
dist_between_segments(a0, a1, b0, b1: [3]f32) -> (dist: f32)

// rot must be normalized.
dist_obb(pos: [3]f32, center, extent: [3]f32, rot: quaternion128) -> f32

// rot must be normalized.
dist_grad_obb(pos: [3]f32, center: [3]f32, extent: [3]f32, rot: quaternion128) -> (dist: f32, grad: [3]f32)
```

### [geom_overlap.odin](geom/geom_overlap.odin)

```odin
test_point_vs_aabb(pos: [3]f32, min, max: [3]f32) -> bool
test_point_vs_aabb_simd_single(pos: #simd[4]f32, min, _max: #simd[4]f32) -> bool
test_point_vs_sphere(pos: [3]f32, center: [3]f32, rad: f32) -> bool
test_point_vs_capsule(pos: [3]f32, p0, p1: [3]f32, rad: f32) -> bool
test_point_vs_obb(pos: [3]f32, center, extent: [3]f32, rot: quaternion128) -> bool
test_sphere_vs_sphere(pos_a: [3]f32, rad_a: f32, pos_b: [3]f32, rad_b: f32) -> bool
test_sphere_vs_box(pos: [3]f32, rad: f32, center, extent: [3]f32) -> bool
test_sphere_vs_aabb(pos: [3]f32, rad: f32, aabb_min, aabb_max: [3]f32) -> bool
test_sphere_vs_triangle(pos: [3]f32, rad: f32, tri: [3][3]f32) -> bool
test_sphere_vs_obb(pos: [3]f32, rad: f32, center: [3]f32, extent: [3]f32, rot: quaternion128) -> bool
test_aabb_vs_aabb(a_min, a_max: [3]f32, b_min, b_max: [3]f32) -> bool
test_capsule_vs_point(p0, p1: [3]f32, rad: f32, pos: [3]f32) -> bool
test_capsule_vs_plane(p0, p1: [3]f32, rad: f32, normal: [3]f32, dist: f32) -> bool
test_capsule_vs_sphere(p0, p1: [3]f32, rad_a: f32, pos: [3]f32, rad_b: f32) -> bool
test_capsule_vs_capsule(a0, a1: [3]f32, a_rad: f32, b0, b1: [3]f32, b_rad: f32) -> bool
test_capsule_vs_triangle(p0, p1: [3]f32, rad: f32, tri: [3][3]f32) -> bool
test_capsule_vs_aabb(p0, p1: [3]f32, rad: f32, min, max: [3]f32) -> bool
test_capsule_vs_box(p0, p1: [3]f32, rad: f32, center, extent: [3]f32) -> bool
test_capsule_vs_obb(p0, p1: [3]f32, rad: f32, center: [3]f32, extent: [3]f32, rot: quaternion128) -> bool
```

### [geom_sweep.odin](geom/geom_sweep.odin)

```odin
sweep_point_vs_plane(pos: [3]f32, move: [3]f32, normal: [3]f32, dist: f32, range: f32 = 1) -> (t: f32, ok: bool)
sweep_point_vs_sphere(pos: [3]f32, move: [3]f32, center: [3]f32, rad: f32, range: f32 = 1) -> (t: f32, ok: bool)

// NOTE: move vector must have length greater than zero.
sweep_point_vs_sphere_simd(pos: [3]#simd[LANES]f32, move: [3]#simd[LANES]f32, move_len2: #simd[LANES]f32, move_len2_inv: #simd[LANES]f32, center: [3]#simd[LANES]f32, rad: #simd[LANES]f32, range: #simd[LANES]f32 = 1) -> (t: #simd[LANES]f32, ok: #simd[LANES]u32)

// NOTE: rays running exactly parallel to one of the planes return miss.
sweep_point_vs_aabb(pos: [3]f32, move: [3]f32, aabb_min: [3]f32, aabb_max: [3]f32, range: f32 = 1) -> (t: f32, ok: bool)

// W component is ignored
sweep_point_vs_aabb_simd_single(pos: #simd[4]f32, inv_move: #simd[4]f32, aabb_min: #simd[4]f32, aabb_max: #simd[4]f32, range: f32 = 1) -> (t: f32, ok: bool)

sweep_point_vs_aabb_simd(pos: [3]#simd[LANES]f32, inv_move: [3]#simd[LANES]f32, aabb_min: [3]#simd[LANES]f32, aabb_max: [3]#simd[LANES]f32, range: #simd[LANES]f32 = 1) -> (t: #simd[LANES]f32, ok: #simd[LANES]u32)
sweep_point_vs_triangle(pos: [3]f32, move: [3]f32, tri: [3][3]f32, range: f32 = 1) -> (t: f32, ok: bool)
sweep_point_vs_triangle_simd(pos: [3]#simd[LANES]f32, move: [3]#simd[LANES]f32, tri: [3][3]#simd[LANES]f32, range: #simd[LANES]f32 = 1) -> (t: #simd[LANES]f32, ok: #simd[LANES]u32)
sweep_point_vs_uncapped_cylinder(pos: [3]f32, move: [3]f32, p0, p1: [3]f32, rad: f32, range: f32 = 1) -> (t: f32, ok: bool)
sweep_point_vs_cylinder(pos: [3]f32, move: [3]f32, p0, p1: [3]f32, rad: f32, range: f32 = 1) -> (t: f32, ok: bool)
sweep_point_vs_capsule(pos: [3]f32, move: [3]f32, p0, p1: [3]f32, rad: f32, range: f32 = 1) -> (t: f32, ok: bool)
sweep_point_vs_obb(pos: [3]f32, move: [3]f32, center: [3]f32, extent: [3]f32, rot: quaternion128, range: f32 = 1) -> (t: f32, ok: bool)

// Inspired by:
sweep_sphere_vs_aabb(pos: [3]f32, move: [3]f32, rad: f32, aabb_min: [3]f32, aabb_max: [3]f32, range: f32 = 1) -> (t: f32, ok: bool)

sweep_sphere_vs_triangle(pos: [3]f32, move: [3]f32, rad: f32, tri: [3][3]f32, range: f32 = 1) -> (t: f32, ok: bool)
sweep_sphere_vs_obb(pos: [3]f32, move: [3]f32, rad: f32, center: [3]f32, extent: [3]f32, rot: quaternion128, range: f32 = 1) -> (t: f32, ok: bool)
```

### [geom_util.odin](geom/geom_util.odin)

```odin
// Assumes it is already normalized
quat_inv_fast(q: quaternion128) -> quaternion128

dot_simd(a, b: [3]#simd[LANES]f32) -> #simd[LANES]f32
cross_simd(a, b: [3]#simd[LANES]f32) -> [3]#simd[LANES]f32
length2_simd(a: [3]#simd[LANES]f32) -> #simd[LANES]f32
```

# GPU

A lightweight cross-platform GPU abstraction layer.

Currently the following APIs are supported:
- D3D11
- WebGPU (both native and web)

## Procedures

### [gpu.odin](gpu/gpu.odin)

```odin
make_sampler_desc(filter: bit_set[Filter], bounds: [3]Texture_Bounds = {.Wrap, .Wrap, .Wrap}, mip_min: f32 = 0, mip_max: f32 = 10, mip_bias: f32 = 0, max_aniso: i32 = 1, comparison: Comparison_Op = .Always) -> Sampler_Desc

// window: platform-specific window pointer. You may use platform.get_native_window_ptr(). Use nil for headless rendering.
init(state: ^State = nil, window: rawptr, allocator := context.allocator) -> bool

shutdown()
begin_frame() -> (ok: bool)
end_frame(sync: bool = true, loc := #caller_location)
make_graphics_pipeline_desc(ps: Shader_Handle, vs: Shader_Handle, color_formats: []Texture_Format, bind_layouts: []Bind_Layout_Handle = {}, vertex_layouts: []Vertex_Layout_Desc = {}, blends: []Blend_Desc = {}, index_format: Index_Format = .Invalid, raster: Raster_Desc = RASTER_DEFAULT, depth: Depth_Desc = DEPTH_NONE) -> (result: Graphics_Pipeline_Desc)
make_graphics_pipeline_desc_from(base_desc: Graphics_Pipeline_Desc, ps: Maybe(Shader_Handle) = nil, vs: Maybe(Shader_Handle) = nil, color_formats: []Maybe(Texture_Format) = nil, bind_layouts: []Maybe(Bind_Layout_Handle) = nil, vertex_layouts: []Maybe(Vertex_Layout_Desc) = nil, blends: []Maybe(Blend_Desc) = nil, index_format: Maybe(Index_Format) = nil, raster: Maybe(Raster_Desc) = nil, depth: Maybe(Depth_Desc) = nil) -> (result: Graphics_Pipeline_Desc)
make_compute_pipeline_desc(cs: Shader_Handle, layouts: [MAX_PIPELINE_BIND_GROUPS]Bind_Layout_Handle) -> (result: Compute_Pipeline_Desc)

// Creates a binding layout used for bind groups and pipelines.
create_bind_layout(handle: ^Bind_Layout_Handle, desc: Bind_Layout_Desc, name := #caller_expression(handle), loc := #caller_location) -> (ok: bool)

create_bind_group(handle: ^Bind_Group_Handle, desc: Bind_Group_Desc, name := #caller_expression(handle), loc := #caller_location) -> (ok: bool)
create_graphics_pipeline(handle: ^Graphics_Pipeline_Handle, desc: Graphics_Pipeline_Desc, name := #caller_expression(handle), loc := #caller_location) -> (ok: bool)
create_compute_pipeline(handle: ^Compute_Pipeline_Handle, desc: Compute_Pipeline_Desc, name := #caller_expression(handle), loc := #caller_location) -> (ok: bool)
create_shader(handle: ^Shader_Handle, data: []byte, kind: Shader_Kind, name := #caller_expression(handle), loc := #caller_location) -> (ok: bool)
create_constants(handle: ^Resource_Handle, size: i32, num: i32 = 1, name := #caller_expression(handle), loc := #caller_location) -> (ok: bool)
make_texture_desc(format: Texture_Format, size: [3]i32, usage: Usage = .Default, #any_int mips: int = 1, flags: bit_set[Texture_Flag] = {}) -> (result: Texture_Desc)
create_texture_2d(handle: ^Resource_Handle, desc: Texture_Desc, data: []byte = nil, name := #caller_expression(handle), loc := #caller_location) -> (ok: bool)
create_texture_3d(handle: ^Resource_Handle, desc: Texture_Desc, data: []byte = nil, name := #caller_expression(handle), loc := #caller_location) -> (ok: bool)

// Must set size or data.
create_buffer(handle: ^Resource_Handle, kind: Buffer_Kind, #any_int stride: int, #any_int size: int = 0, usage: Usage = .Default, data: []u8 = nil, name := #caller_expression(handle), loc := #caller_location) -> (ok: bool)

resize_swapchain(window: rawptr, size: [2]i32) -> (ok: bool)

// Recreates and clears the texture! Use purely as an util for keeping the old handle.
resize_texture(handle: ^Resource_Handle, size: [3]i32) -> (ok: bool)

destroy :: proc{destroy_shader, destroy_resource, destroy_bind_group, destroy_bind_layout, destroy_graphics_pipeline, destroy_compute_pipeline}
destroy_shader(handle: Shader_Handle) -> bool
destroy_resource(handle: Resource_Handle) -> bool
destroy_bind_group(handle: Bind_Group_Handle) -> bool
destroy_bind_layout(handle: Bind_Layout_Handle) -> bool
destroy_graphics_pipeline(handle: Graphics_Pipeline_Handle) -> bool
destroy_compute_pipeline(handle: Compute_Pipeline_Handle) -> bool
scope_graphics_pass(name: string, desc: Graphics_Pass_Desc, loc := #caller_location) -> bool
begin_graphics_pass(name: string, desc: Graphics_Pass_Desc, loc := #caller_location)
end_graphics_pass()

// consts_indices: specify index of which constant to use, per each bound constant buffer.
set_bind_group(#any_int slot: int, handle: Bind_Group_Handle, consts_indices: []u32 = nil)

set_vertex_buffer(slot: int, handle: Resource_Handle, #any_int offset: int = 0)
set_index_buffer(handle: Resource_Handle, format: Index_Format, #any_int offset: int = 0)
set_graphics_pipeline(handle: Graphics_Pipeline_Handle, loc := #caller_location)
scope_compute_pass(name: string, loc := #caller_location) -> bool
begin_compute_pass(name: string, loc := #caller_location)
end_compute_pass()
set_compute_pipeline(handle: Compute_Pipeline_Handle)

// Constant updates are realized at final queue submits at frame end. This means
update_constants(handle: Resource_Handle, data: []byte, offset := 0, loc := #caller_location)

// "buffers" can be multiple separate slices of CPU memory, written consecutively to the GPU memory.
update_buffer(handle: Resource_Handle, offset := 0, buffers: ..[]byte, loc := #caller_location) -> bool

// Writes new contents into 2D textures, 2D texture arrays or 3D textures.
update_texture(handle: Resource_Handle, data: []byte, size: [3]i32 = 0, offset: [3]i32 = 0) -> bool

// offsets are measured in elements, not bytes
draw_non_indexed(#any_int vertex_num: int, #any_int instance_num: int = 1, #any_int vertex_offset: int = 0, #any_int instance_offset: int = 0)

// offsets are measured in elements, not bytes
draw_indexed(#any_int index_num: int, #any_int instance_num: int = 1, #any_int index_offset: int = 0, #any_int vertex_offset: int = 0, #any_int instance_offset: int = 0)

dispatch_compute(size: [3]i32)
copy_texture(dst_handle: Resource_Handle, src_handle: Resource_Handle) -> bool
map_texture(handle: Resource_Handle) -> (: Mapped_Data, : bool)
unmap_texture(handle: Resource_Handle) -> bool
set_scissor(min: [2]i32, max: [2]i32)
get_buffer_size(handle: Resource_Handle) -> (result: int, ok: bool)
get_resource_kind(handle: Resource_Handle) -> (result: Resource_Kind, ok: bool)
get_texture_format(handle: Resource_Handle) -> (result: Texture_Format, ok: bool)
validate_pass_desc(id: base.Debug_ID, desc: Graphics_Pass_Desc, loc := #caller_location)
validate_bind_layout_desc(id: base.Debug_ID, desc: Bind_Layout_Desc, loc := #caller_location)
validate_bind_group_desc(id: base.Debug_ID, desc: Bind_Group_Desc, loc := #caller_location)
validate_graphics_pipeline_desc(id: base.Debug_ID, desc: Graphics_Pipeline_Desc, loc := #caller_location)
validate_graphics_pipeline_for_pass(id: base.Debug_ID, pip: Graphics_Pipeline_Desc, pass: Graphics_Pass_Desc, loc := #caller_location)
validate_compute_pipeline_desc(id: base.Debug_ID, desc: Compute_Pipeline_Desc, loc := #caller_location)
is_texture_format_depth_stencil(format: Texture_Format) -> bool
get_texture_format_num_channels(format: Texture_Format) -> int
get_texture_format_pixel_size(format: Texture_Format) -> int
get_vertex_format_size(format: Vertex_Format) -> int
```

### [gpu_util.odin](gpu/gpu_util.odin)

```odin
// Make vertex layout from a struct type using RTTI.
make_vertex_layout($T: typeid, mode: Vertex_Step_Mode, loc := #caller_location) -> (result: Vertex_Layout_Desc)
```

# IMGUI

Includes Dear ImGui bindings, platform and a GPU backend. Supports WASM builds.

To set up, run this command which clones the necessary files and compiles them:
```
cd imgui
odin run build
```

In case you want to rebuild shaders, run:
```
cd ravn
odin run shaderc -- imgui\imgui_impl_gpu -targets:DXBC,WGSL -release
```

## Procedures

### [imgui.odin](imgui/imgui.odin)

```odin
// Verify ABI compatibility between caller code and compiled version of Dear ImGui.
CHECKVERSION()
```

### [imgui_wrapper.odin](imgui/imgui_wrapper.odin)

```odin
window(name: cstring, p_open: ^bool = nil, flags: WindowFlags = {}) -> bool
text(format: string, args: ..any)
dump(val: any, name := #caller_expression(val))
main_menu_bar() -> bool
disabled(disabled := true) -> bool
combo_enum(label: cstring, val: ^$T, flags: ComboFlags = {}) -> (change: bool)
tooltip(format: string, args: ..any)
tree(label: cstring, flags: TreeNodeFlags = {}) -> bool
tree_str(id: cstring, str: cstring, flags: TreeNodeFlags = {}) -> bool
popup(id: cstring, flags: WindowFlags = {}) -> bool
id_int(#any_int x: i32)
id_cstr(str: cstring)
id_str(str: string)
id_ptr(ptr: rawptr)
```

# IMGUI_IMPL_GPU

## Procedures

### [imgui_impl_gpu.odin](imgui/imgui_impl_gpu/imgui_impl_gpu.odin)

```odin
init(target_format: gpu.Texture_Format = .Swapchain, allocator := context.allocator) -> bool
shutdown()
new_frame()

// Call outside a draw pass
upload_draw_data(data: ^imgui.DrawData)

// Call inside a draw pass
render_draw_data(data: ^imgui.DrawData)
```

# IMGUI_IMPL_PLATFORM

## Procedures

### [imgui_impl_platform.odin](imgui/imgui_impl_platform/imgui_impl_platform.odin)

```odin
init(window: platform.Window, allocator := context.allocator)
shutdown()
new_frame()
update_mouse_cursor()
process_event(event: platform.Event)
```

# IMGUI_UTIL

## Procedures

### [imgui_util.odin](imgui/imgui_util/imgui_util.odin)

```odin
init(window: platform.Window)
shutdown()
new_frame()
render_pass(color := gpu.SWAPCHAIN_HANDLE, clear_mode: gpu.Clear_Mode = .Keep, clear_val: [4]f32 = 0)
```

### [imgui_util_style.odin](imgui/imgui_util/imgui_util_style.odin)

```odin
set_palette_style(palette := RAVN_DARK_PALETTE, style: ^imgui.Style = nil)
```

# INPUT

High level keyboard/mouse/gamepad input package, it processed the input events from platform package into a more flexible API.
Includes input buffering. The state is fully static and simply copyable, so saving and restoring is trivial.

Basic usage:
- `input.update(delta)` every frame
- `input.apply_event(event)` in platform event polling loop
Then you can use `button_down/pressed/released` etc anywhere in the app.

## Procedures

### [input.odin](input/input.odin)

```odin
init(state: ^State = nil, allocator := context.allocator)
shutdown()
update(delta: f32)
apply_event(event: platform.Event)
button_down(button: Button) -> bool

// Down time is 0 on pressed.
button_down_time(button: Button) -> f32

button_repeated(button: Button) -> bool
button_released(button: Button) -> bool

// buf: buffering window duration in seconds
button_pressed(button: Button, buf: f32 = 0) -> bool

// NOTE: [0, 0] is the bottom left corner.
mouse_pos() -> [2]f32

// Positive Y is up.
mouse_delta() -> [2]f32

scroll_delta() -> [2]f32
gamepad_connected(gamepad_index: int) -> bool
gamepad_axis(gamepad_index: int, axis: Gamepad_Axis, deadzone: f32 = DEFAULT_DEADZONE) -> f32
gamepad_stick(gamepad_index: int, stick: Gamepad_Stick, deadzone: f32 = DEFAULT_DEADZONE) -> [2]f32
gamepad_down(gamepad_index: int, button: Gamepad_Button) -> bool

// Down time is 0 on pressed
gamepad_down_time(gamepad_index: int, button: Gamepad_Button) -> f32

gamepad_repeated(gamepad_index: int, button: Gamepad_Button) -> bool
gamepad_released(gamepad_index: int, button: Gamepad_Button) -> bool

// buf: buffering window duration in seconds
gamepad_pressed(gamepad_index: int, button: Gamepad_Button, buf: f32 = 0) -> bool

button_buffer_update(buf: ^Button_Buffer($T), delta: f32)
button_buffer_apply_press(buf: ^Button_Buffer($T), elem: T)
button_buffer_apply_release(buf: ^Button_Buffer($T), elem: T)
gamepad_apply_state(gpad: ^Gamepad, state: platform.Gamepad_State)
```

# PLATFORM

Abstracts window management, input events and similar.

## Procedures

### [platform.odin](platform/platform.odin)

```odin
init(state: ^State = nil, allocator := context.allocator)
shutdown()
clipboard_set(data: string) -> bool
clipboard_get(allocator := context.temp_allocator) -> (: string, : bool)
get_gamepad_state(#any_int index: int) -> (result: Gamepad_State, ok: bool)
set_gamepad_feedback(#any_int index: int, output: Gamepad_Feedback) -> bool
get_user_data_dir(allocator := context.allocator) -> string
set_mouse_relative(window: Window, relative: bool) -> (ok: bool)
register_default_exception_handler()
open_url(url: string)
set_cursor_visible(visible: bool)
set_cursor_icon(icon: Cursor_Icon)
create_window(name: string, style: Window_Style = .Regular, rect: Rect = {}) -> Window
destroy_window(window: Window)
set_window_title(window: Window, name: string)
set_window_style(window: Window, style: Window_Style)
set_window_pos(window: Window, pos: [2]i32)
set_window_size(window: Window, size: [2]i32)

// Drawable area within the window, without decorators.
get_window_rect(window: Window) -> Rect

set_mouse_pos_window_relative(window: Window, pos: [2]i32)
is_window_minimized(window: Window) -> bool
is_window_focused(window: Window) -> bool
get_window_dpi_scale(window: Window) -> f32

// HWND on windows
get_native_window_ptr(window: Window) -> rawptr

poll_window_events(window: Window) -> (event: Event, should_continue: bool)
get_main_monitor_rect() -> Rect
file_dialog(mode: File_Dialog_Mode, default_path: string, patterns: []File_Pattern, title := "") -> (: string, : bool)
```

### [platform_windows.odin](platform/platform_windows.odin)

```odin
win32_set_message_hook_proc(message_hook: Win32_Message_Hook_Proc, data: rawptr = nil)
```

# SCENE

Importer for RSCN, a binary 3D scene format. Also includes a blender exporter.
There is a scene->string formatter for debug/testing purposes.

The format is designed to just be memory mapped and ready to go.

Example commandline usage:
```
odin run ravn\scene -- my_scene.rscn -data -stats
```

## Procedures

### [scene.odin](scene/scene.odin)

```odin
load :: proc{load_from_path, load_from_vfs, load_from_data}
load_from_path(path: string, allocator := context.allocator) -> (result: Scene, err: Error)
load_from_vfs(fs: vfs.VFS, path: string, allocator := context.allocator) -> (result: Scene, err: Error)
load_from_data(data: []byte) -> (result: Scene, err: Error)

// Range is offset + len
range_is_valid(data: []$T, range: $R/Range($I)) -> bool

is_in_range(range: $R/Range($I), index: I) -> bool

// Range is offset + len
get_range_slice(data: []$T, range: $R/Range($I)) -> []T

get_string(scn: Scene, range: String_Range) -> string
get_bones(scn: Scene, range: Range(u32)) -> []Bone
get_anims(scn: Scene, range: Range(u32)) -> []Anim
get_mesh_verts(scn: Scene, range: Range(u32)) -> []Mesh_Vert
get_skin_verts(scn: Scene, range: Range(u32)) -> []Skin_Vert
get_spline_verts(scn: Scene, range: Range(u32)) -> []Spline_Vert
get_indices(scn: Scene, range: Range(u32)) -> []u32
get_anim_curves(scn: Scene, range: Range(u32)) -> []Anim_Curve
get_anim_frames(scn: Scene, range: Range(u32)) -> []Anim_Frame
```

### [scene_main.odin](scene/scene_main.odin)

```odin
// Dump util
main()
```

### [scene_string.odin](scene/scene_string.odin)

```odin
to_string(scn: Scene, include_data := false, allocator := context.allocator) -> string
```

### [scene_validation.odin](scene/scene_validation.odin)

```odin
validate(scn: Scene) -> bool
```

# SHADERC

Abstracts interface to slang and d3dcompiler.

## Setup
- Windows: copy `slang-compiler.dll` into your project or make sure it's in your path
- Linux: copy `libslang-compiler.so.*` as `libslang.so` into your project or make sure it's in your path

## Commandline Tool

A tool for compiling individual shader files or entire shader folders is includes.
It filters based on `vs/ps/cs.slang` file extensions.

Usage:
```
odin run shaderc -- -help
odin run shaderc -debug -- foo.vs.slang -targets:DXBC
odin run shaderc -debug -- my_shader_directory -targets:DXBC,WGSL,HLSL -release
```

## Procedures

### [shaderc.odin](shaderc/shaderc.odin)

```odin
init(state_ptr: ^State = nil, allocator := context.allocator) -> bool
shutdown()
get_target_file_ext(target: Target) -> string
compile :: proc{compile_from_path, compile_from_vfs, compile_from_source}
compile_from_path(path: string, opts: Options, allocator := context.allocator, loc := #caller_location) -> (result: []byte, ok: bool)
compile_from_vfs(fs: vfs.VFS, path: string, opts: Options, allocator := context.allocator, loc := #caller_location) -> (result: []byte, ok: bool)
get_path_stage(path: string) -> Stage
compile_from_source(name: string, source: string, opts: Options, allocator := context.allocator, loc := #caller_location) -> (result: []byte, ok: bool)
os_fs_include_proc(path: string, opts: Options) -> (: string, : bool)

// To use, the options 'user' pointer param must be configured to the VFS.
vfs_include_proc(path: string, opts: Options) -> (: string, : bool)
```

### [shaderc_main.odin](shaderc/shaderc_main.odin)

```odin
// Commandline shader compilation util
main()
```

# UTIL

Collection of many unrelated procedures useful to general game development or implementing features common in many RAVN projects.

## Procedures

### [util_camera.odin](util/util_camera.odin)

```odin
make_perspective_3d_camera(screen: [2]f32, pos: [3]f32, rot: quaternion128, fov: f32 = math.PI * 0.5) -> Camera
make_orthographic_3d_camera(screen: [2]f32, pos: [3]f32, rot: quaternion128, fov: f32 = 1) -> Camera
make_2d_camera(screen: [2]f32, pos: [3]f32 = 0, fov: [2]f32 = 1.0, angle: f32 = 0) -> Camera
make_screen_camera(screen: [2]f32, pos: [3]f32 = 0) -> Camera
orthographic_projection(left, right, top, bottom: f32, near: f32 = 0.01, far: f32 = 1000.0) -> (result: matrix[4, 4]f32)

// left handed reverse Z
perspective_projection(screen: [2]f32, fov: f32, near: f32 = 0.01, far: f32 = 1000.0) -> (result: matrix[4, 4]f32)

calc_camera_world_to_view_matrix(camera: Camera) -> (result: matrix[4, 4]f32)
calc_camera_world_to_clip_matrix(camera: Camera) -> (result: matrix[4, 4]f32)
calc_camera_frustum(cam: Camera) -> Frustum
calc_matrix_frustum(clip_to_world: matrix[4, 4]f32) -> (result: Frustum)
is_box_in_frustum(fru: Frustum, pos: [3]f32, rad: [3]f32) -> bool
is_sphere_in_frustum(fru: Frustum, pos: [3]f32, rad: f32) -> bool

// Returns the ray direction.
screen_to_world_ray(pos: [2]f32, cam: Camera, screen_size: [2]f32) -> [3]f32
```

### [util_cp437.odin](util/util_cp437.odin)

```odin
rune_to_cp437(r: rune) -> u8

// CP437 -> Unicode. Use when iterating over encoded text to print it.
cp437_to_rune(ch: u8) -> rune
```

### [util_hot.odin](util/util_hot.odin)

```odin
hash_type($T: typeid) -> u64
```

### [util_math.odin](util/util_math.odin)

```odin
// Convert degrees to radians
deg(degrees: f32) -> (radians: f32)

// Linear interpolation
lerp(a, b: $T, t: f32) -> T

// Exponential lerp. Multiply rate by delta to get frame rate independent interpolation
lexp(a, b: $T, rate: f32) -> T

slexp(a, b: $T, rate: f32) -> T
nlerp(a, b: $T, t: f32) -> T
nlexp(a, b: $T, rate: f32) -> T
move_towards :: proc{move_towards_scalar, move_towards_vec, move_towards_quat}
move_towards_scalar(x, target: f32, rate: f32) -> f32
move_towards_vec(x, target: [$N]$E, rate: E) -> [N]E
move_towards_quat(x, target: $Q, rate: f32) -> Q
int_cast($Dst: typeid, v: $Src) -> Dst

// Counter-clockwise. Negate to do clockwise.
rot90(v: [2]$T) -> [2]T

// Returns value in 0..1 range.
unlerp(a, b: f32, x: f32) -> f32

// Linearly transform x from range a0..a1 to b0..b1
remap(x, a0, a1: f32, b0: f32 = 0, b1: f32 = 1) -> f32

remap_clamped(x, a0, a1: f32, b0: f32 = 0, b1: f32 = 1) -> f32
remap_smooth(x, a0, a1: f32, b0: f32 = 0, b1: f32 = 1) -> f32
smoothstep(edge0, edge1, x: f32) -> f32
luminance(rgb: [3]f32) -> f32
floor :: proc{floor_f32, floor_vec}
floor_vec(x: [$N]f32) -> [N]f32
floor_f32(x: f32) -> f32

// RGB only!
hex_color(hex: u32) -> [4]f32

// Oklab lerp - Better color gradients than regular lerp()
oklerp(a, b: [4]f32, t: f32) -> (result: [4]f32)

// 0 -> Red, 0.5 -> Blue, 1 -> Green
heatmap_color(val: f32) -> (result: [4]f32)

// ZXY order for first-person view.
euler_rot(angles: [3]f32) -> quaternion128

clamp_length(v: [$N]f32, min: f32 = 0, max: f32 = 1) -> [N]f32

// Spring Integration
spring(x, v: ^$T, x_target: T, damp: f32, freq: f32, delta: f32)

// Utility for springs where X and V are packed in an array.
spring2(xv: ^[2]$T, x_target: T, damp: f32, freq: f32, delta: f32)

// https://gist.github.com/jakubtomsu/d25210b55037858c3ed35fe00182f92a
approx_nexp(x: f32) -> (result: f32)

// Input is vector from a sphere.
encode_octahedral(n: [3]f32) -> [2]f32

// Result is normalized vector on a sphere
decode_octahedral(f: [2]f32) -> [3]f32

transform_make(pos: [3]f32 = 0, scale: [3]f32 = 1, rot: quaternion128 = 1) -> Transform
transform_make_angle_axis(pos: [3]f32 = 0, scale: [3]f32 = 1, angle: f32 = 0, axis: [3]f32 = {0, 1, 0}) -> Transform
transform_point(tran: Transform, point: [3]f32) -> [3]f32
transform_mul(parent, child: Transform) -> Transform
transform_inv(tran: Transform) -> Transform
```

### [util_rect.odin](util/util_rect.odin)

```odin
rect_make(min: [2]f32, full_size: [2]f32) -> Rect
rect_make_centered(pos: [2]f32, half_size: [2]f32) -> Rect
rect_center(r: Rect) -> [2]f32
rect_anchor(r: Rect, anchor: [2]f32) -> [2]f32
rect_full_size(r: Rect) -> [2]f32
rect_expand(r: Rect, a: [2]f32) -> Rect
rect_scale(r: Rect, a: [2]f32) -> Rect
rect_contains_point(r: Rect, p: [2]f32) -> bool
rect_clamp_point(r: Rect, p: [2]f32) -> [2]f32
rect_cut_left(r: ^Rect, a: f32) -> Rect
rect_cut_right(r: ^Rect, a: f32) -> Rect
rect_cut_top(r: ^Rect, a: f32) -> Rect
rect_cut_bottom(r: ^Rect, a: f32) -> Rect
rect_split_left(r: ^Rect, t: f32) -> Rect
rect_split_right(r: ^Rect, t: f32) -> Rect
rect_split_top(r: ^Rect, t: f32) -> Rect
rect_split_bottom(r: ^Rect, t: f32) -> Rect
```

### [util_shaderc_gpu_glue.odin](util/util_shaderc_gpu_glue.odin)

```odin
shader_kind_from_stage(stage: shaderc.Stage) -> gpu.Shader_Kind
shader_kind_from_path(path: string) -> gpu.Shader_Kind
load_shader(handle: ^gpu.Shader_Handle, fs: vfs.VFS, path: string, name := #caller_expression(handle), loc := #caller_location) -> bool
```

# VFS

Implements a simple, in-memory, additive virtual file system.

This lets you use the same asset loading code regardless of where the actual file data exists. This means you can for example load assets straight from disk in debug builds, and `#load`/`#load_directory` the files in web builds.

The usage looks like this:
- `vfs.make()` initializes an empty FS, ideally with your arena allocator
- `vfs.add_*` registers file byte slices to a particular file name
- `vfs.read_file()` gives you the file data.

Eventually, other RAVN packages should support VFS directly, as an alternative to `load_from_path`-like procedures that load from the OS.

See the triangle example for a basic VFS usage for loading shaders.

## Procedures

### [vfs.odin](vfs/vfs.odin)

```odin
// Initializes an empty file system. It is recommended to use an arena-based allocator.
make(allocator := context.allocator) -> VFS

// Checks if a file exists
is_file(fs: VFS, path: string, loc := #caller_location) -> bool

// Returns slice of the file data. Fast, all loading happens when files are added.
read_file(fs: VFS, path: string, loc := #caller_location) -> (: []byte, : bool)

// Registers a slice of bytes into the file system. Replaces any previous entries.
add_file_data(fs: ^VFS, path: string, data: []byte, loc := #caller_location)

// Reads a file from the OS file system and registers the data
add_file(fs: ^VFS, path: string, loc := #caller_location) -> bool

// Adds all files in a directory.
add_dir(fs: ^VFS, path: string, loc := #caller_location) -> bool

// Adds all files of a directory baked into the executable. Useful for WASM builds.
add_const_dir(fs: ^VFS, files: []runtime.Load_Directory_File, prefix: string = ".", loc := #caller_location)

norm_path(path: string, allocator := context.temp_allocator) -> string
```

