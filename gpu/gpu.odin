#+vet explicit-allocators shadowing style unused
package ravn_gpu

import "core:slice"
import "core:log"
import "../base"
import "base:runtime"

RELEASE :: #config(GPU_RELEASE, base.RELEASE)

BACKEND :: #config(GPU_BACKEND, DEFAULT_BACKEND)

BACKEND_D3D11 :: "D3D11"
BACKEND_WGPU :: "WGPU"
BACKEND_DUMMY :: "Dummy"

when ODIN_OS == .Windows {
    DEFAULT_BACKEND :: BACKEND_D3D11
} else when ODIN_OS == .JS {
    DEFAULT_BACKEND :: BACKEND_WGPU
} else when ODIN_OS == .Linux || ODIN_OS == .Darwin {
    DEFAULT_BACKEND :: BACKEND_WGPU
} else {
    #panic("Platform not supported")
    DEFAULT_BACKEND :: BACKEND_DUMMY
}

// If you ever hit the pipeline limit it's probably a good idea to investigate
// *why* you have so many pipelines in the first place!
MAX_GRAPHICS_PIPELINES  :: #config(GPU_MAX_GRAPHICS_PIPELINES, 64)
MAX_COMPUTE_PIPELINES   :: #config(GPU_MAX_COMPUTE_PIPELINES, 64)
MAX_RESOURCES           :: #config(GPU_MAX_RESOURCES, 1024)
MAX_SHADERS             :: #config(GPU_MAX_SHADERS, 64)
MAX_CONSTANTS           :: #config(GPU_MAX_CONSTANTS, 64)
MAX_BIND_LAYOUTS        :: #config(GPU_MAX_BIND_LAYOUTS, 64)
MAX_BIND_GROUPS         :: #config(GPU_MAX_BIND_GROUPS, 64)

// All constant buffer elements have to be aligned to this number of bytes.
CONSTANTS_ALIGN :: 256

// Limits are based on the D3D11 resource limits, sometimes smaller to keep things in a reasonable range.
// https://learn.microsoft.com/en-us/windows/win32/direct3d11/overviews-direct3d-11-resources-limits

MAX_TEXTURE_2D_SIZE         :: 4096
MAX_TEXTURE_3D_SIZE         :: 1024
MAX_TEXTURE_ARRAY_DEPTH     :: 1024
MAX_CONSTANT_BUFFER_SIZE    :: 4096
MAX_DISPATCH_SIZE           :: 1024 * 16 // per dimension

MAX_VERTEX_LAYOUT_SLOTS   :: 16
MAX_BOUND_RENDER_TEXTURES :: 4

BIND_GROUP_CONSTANTS_SLOT_SHIFT :: 0
BIND_GROUP_SAMPLER_SLOT_SHIFT :: BIND_GROUP_CONSTANTS_SLOT_SHIFT + MAX_BIND_GROUP_CONSTANTS
BIND_GROUP_RESOURCE_SLOT_SHIFT :: BIND_GROUP_SAMPLER_SLOT_SHIFT + MAX_BIND_GROUP_SAMPLERS
BIND_GROUP_RW_RESOURCE_SLOT_SHIFT :: BIND_GROUP_RESOURCE_SLOT_SHIFT + MAX_BIND_GROUP_RESOURCES

// Special handle to internal swapchain texture. Not an actual resource.
SWAPCHAIN_HANDLE :: Resource_Handle{index = max(base.Handle_Index), gen = 0}

Graphics_Pipeline_Handle :: distinct base.Handle
Compute_Pipeline_Handle :: distinct base.Handle
Shader_Handle :: distinct base.Handle
Resource_Handle :: distinct base.Handle
Bind_Layout_Handle :: distinct base.Handle
Bind_Group_Handle :: distinct base.Handle

// Holds all global state.
_state: ^State

State :: struct #align(4096) {
    using native:                   _State,
    state_allocator:                runtime.Allocator,
    allocator:                      runtime.Allocator,
    in_frame:                       bool,
    init_context:                   runtime.Context,
    // On WebGPU, the initialization is async.
    init_done:                      bool,
    has_swapchain:                  bool,
    swapchain_size:                 [2]i32,

    graphics_pipelines:             base.Static_Pool(MAX_GRAPHICS_PIPELINES, Graphics_Pipeline_State, Graphics_Pipeline_Handle),
    compute_pipelines:              base.Static_Pool(MAX_COMPUTE_PIPELINES, Compute_Pipeline_State, Compute_Pipeline_Handle),
    resources:                      base.Static_Pool(MAX_RESOURCES, Resource_State, Resource_Handle),
    bind_layouts:                   base.Static_Pool(MAX_BIND_LAYOUTS, Bind_Layout_State, Bind_Layout_Handle),
    bind_groups:                    base.Static_Pool(MAX_BIND_GROUPS, Bind_Group_State, Bind_Group_Handle),
    shaders:                        base.Static_Pool(MAX_SHADERS, Shader_State, Shader_Handle),

    encoder:                        Command_Encoder_State,
}

Command_Encoder_State :: struct {
    mode:                       Command_Encoder_Mode,
    id:                         base.Debug_ID,

    graphics_pass_desc:         Graphics_Pass_Desc,
    graphics_pipeline:          Graphics_Pipeline_Handle,
    graphics_pipeline_desc:     Graphics_Pipeline_Desc,
    graphics_index_format:      Index_Format,
    graphics_framebuffer_size:  [2]i32,

    compute_pipeline:           Compute_Pipeline_Handle,
    compute_pipeline_desc:      Compute_Pipeline_Desc,
}

Command_Encoder_Mode :: enum u8 {
    None,
    Graphics,
    Compute,
}

Graphics_Pipeline_State :: struct #all_or_none {
    using native:   _Graphics_Pipeline_State,
    desc:           Graphics_Pipeline_Desc,
    id:             base.Debug_ID,
}

Compute_Pipeline_State :: struct #all_or_none {
    using native:   _Compute_Pipeline_State,
    desc:           Compute_Pipeline_Desc,
    id:             base.Debug_ID,
}

Shader_State :: struct #all_or_none {
    using native:   _Shader_State,
    kind:           Shader_Kind,
    id:             base.Debug_ID,
    data:           []byte,
}

Resource_State :: struct #all_or_none {
    using native:       _Resource_State,
    kind:               Resource_Kind,
    using desc:         struct #raw_union {
        tex_desc:       Texture_Desc,
        buf_desc:       Buffer_Desc,
        consts_desc:    Constants_Desc,
    },
    id:                 base.Debug_ID,
}

Constants_Desc :: struct #all_or_none {
    size:   i32,
    num:    i32,
}

Texture_Desc :: struct #all_or_none {
    size:               [3]i32,
    format:             Texture_Format,
    usage:              Usage,
    mips:               u8,
    flags:              bit_set[Texture_Flag],
}

Texture_Flag :: enum u8 {
    Render_Texture,
    RW_Resource,
}

Buffer_Desc :: struct #all_or_none {
    size:   i32,
    stride: u16,
    kind:   Buffer_Kind,
    usage:  Usage,
}

Bind_Layout_State :: struct #all_or_none {
    using native:   _Bind_Layout_State,
    desc:           Bind_Layout_Desc,
    id:             base.Debug_ID,
}

Bind_Group_State :: struct #all_or_none {
    using native:   _Bind_Group_State,
    consts:         [dynamic; MAX_BIND_GROUP_CONSTANTS]Resource_Handle,
    consts_sizes:   [MAX_BIND_GROUP_CONSTANTS]u16,
    id:             base.Debug_ID,
}

Graphics_Pipeline_Desc :: struct #align(64) #all_or_none {
    ps:                 Shader_Handle,
    vs:                 Shader_Handle,
    index_format:       Index_Format,
    using raster:       Raster_Desc,
    depth:              Depth_Desc,
    blends:             [MAX_BOUND_RENDER_TEXTURES]Blend_Desc,
    color_formats:      [MAX_BOUND_RENDER_TEXTURES]Texture_Format,
    bind_layouts:       [MAX_PIPELINE_BIND_GROUPS]Bind_Layout_Handle,
    vertex_layouts:     [MAX_PIPELINE_VERTEX_LAYOUTS]Vertex_Layout_Desc,
}

Raster_Desc :: struct #all_or_none {
    topo:   Topology,
    fill:   Fill_Mode,
    cull:   Cull_Mode,
}

RASTER_DEFAULT :: Raster_Desc{.Triangles, .Solid, .None}

Depth_Desc :: struct #all_or_none {
    format:     Texture_Format,
    comparison: Comparison_Op,
    write:      bool,
    bias:       i32,
}

DEPTH_NONE :: Depth_Desc{.Invalid, .Always, false, 0}

// Layout of a single contiguous vertex data channel
Vertex_Layout_Desc :: struct #all_or_none {
    slots:  [MAX_VERTEX_LAYOUT_SLOTS]Vertex_Format,
    mode:   Vertex_Step_Mode,
}

Vertex_Step_Mode :: enum u8 {
    Vertex = 0,
    Instance,
}

Compute_Pipeline_Desc :: struct #all_or_none {
    cs:                 Shader_Handle,
    bind_layouts:       [MAX_PIPELINE_BIND_GROUPS]Bind_Layout_Handle,
}

Bind_Layout_Desc :: [dynamic; NUM_TOTAL_BIND_GROUP_SLOTS]Bind_Layout_Slot_Desc

Bind_Layout_Slot_Kind :: enum u8 {
    Sampler,
    Constants,
    Resource_Buffer,
    Resource_Texture_2D,
    Resource_Texture_2D_Array,
    Resource_Texture_3D,
    RW_Resource_Buffer,
    RW_Resource_Texture_2D,
    RW_Resource_Texture_2D_Array,
    RW_Resource_Texture_3D,
}

Bind_Layout_Slot_Desc :: struct {
    kind:   Bind_Layout_Slot_Kind,
    stages: bit_set[Shader_Kind],
    format: Texture_Format, // only needed for RW resources!
}

// Describes a full set of resources accessible to a pipeline
Bind_Group_Desc :: struct #all_or_none {
    layout: Bind_Layout_Handle,
    slots:  [dynamic; NUM_TOTAL_BIND_GROUP_SLOTS]Bind_Group_Slot_Desc,
}

Bind_Group_Slot_Desc :: struct {
    resource:   Resource_Handle,
    sampler:    Sampler_Desc,
}

Graphics_Pass_Desc :: struct {
    colors: [MAX_BOUND_RENDER_TEXTURES]Graphics_Pass_Color_Desc,
    depth:  Graphics_Pass_Depth_Desc,
}

Graphics_Pass_Color_Desc :: struct {
    resource:   Resource_Handle,
    clear_mode: Clear_Mode,
    clear_val:  [4]f32,
}

Graphics_Pass_Depth_Desc :: struct {
    resource:   Resource_Handle,
    clear_mode: Clear_Mode,
    clear_val:  f32,
}

Clear_Mode :: enum u8 {
    Keep = 0,
    Clear,
    Undefined,
}

Buffer_Kind :: enum u8 {
    Invalid = 0,
    Storage,
    Vertex,
    Index,
}

Mapped_Data :: struct #all_or_none {
    ptr:            rawptr,
    row_pitch:      u32,
    depth_pitch:    u32,
}

Sampler_Desc :: struct #all_or_none {
    filter:         bit_set[Filter],
    bounds:         [3]Texture_Bounds,
    comparison:     Comparison_Op,
    max_aniso:      u8,
    mip_min:        f32,
    mip_max:        f32,
    mip_bias:       f32,
}

// Note: zero value of this structure means no blending
Blend_Desc :: struct #all_or_none {
    src_color:  Blend_Factor,
    dst_color:  Blend_Factor,
    src_alpha:  Blend_Factor,
    dst_alpha:  Blend_Factor,
    op_color:   Blend_Op,
    op_alpha:   Blend_Op,
}

Blend_Op :: enum u8 {
    Add,
    Sub,
    Reverse_Sub,
    Min,
    Max,
}

Blend_Factor :: enum u8 {
    Zero = 0,
    Src_Alpha,
    One,
    Src_Color,
    One_Minus_Src_Color,
    One_Minus_Src_Alpha,
    Dst_Alpha,
    One_Minus_Dst_Alpha,
    Dst_Color,
    One_Minus_Dst_Color,
    Src_Alpha_Sat,
}

BLEND_OPAQUE :: Blend_Desc{}

BLEND_ALPHA :: Blend_Desc {
    src_color   = .Src_Alpha,
    dst_color   = .One_Minus_Src_Alpha,
    src_alpha   = .Src_Alpha,
    dst_alpha   = .One_Minus_Src_Alpha,
    op_color    = .Add,
    op_alpha    = .Add,
}

BLEND_PREMULTIPLIED_ALPHA :: Blend_Desc {
    src_color   = .One,
    dst_color   = .One_Minus_Src_Alpha,
    src_alpha   = .One,
    dst_alpha   = .One_Minus_Src_Alpha,
    op_color    = .Add,
    op_alpha    = .Add,
}

BLEND_ADDITIVE :: Blend_Desc {
    src_color   = .Src_Alpha,
    dst_color   = .Dst_Alpha,
    src_alpha   = .Src_Alpha,
    dst_alpha   = .Dst_Alpha,
    op_color    = .Add,
    op_alpha    = .Add,
}

Shader_Kind :: enum u8 {
    Invalid = 0,
    Vertex,
    Pixel,
    Compute,
}

Resource_Kind :: enum u8 {
    Invalid = 0,
    Constants,
    Buffer,
    Texture2D, // can be an array
    Texture3D,
}

Index_Format :: enum u8 {
    Invalid = 0,
    U16,
    U32,
}

Usage :: enum u8 {
    // Expects occasional data changes.
    Default = 0,
    // The data is never gonna change after upload.
    Immutable,
    // Expects frequent data changes, every frame etc.
    Dynamic,
    // For GPU->CPU texture readback
    Staging,
}

Topology :: enum u8 {
    Invalid = 0,
    Triangles,
    Lines,
}

// Triangle fill mode
Fill_Mode :: enum u8 {
    Invalid = 0,
    Solid,
    Wireframe, // NOTE: Not supported on WebGPU. The triangles will default to 'Solid'.
}

// Triangle face culling, the specified side of a triangle is ignored when shading.
Cull_Mode :: enum u8 {
    Invalid = 0,
    None,
    Front,
    Back,
}

// Sampler filtering kind
Filter :: enum u8 {
    Min, // Zoomed out, details alias
    Mag, // Zoomed in, details interpolate
    Mip, // Non sharp mip transition
}

// Addressing mode
Texture_Bounds :: enum u8 {
    Wrap = 0,
    Mirror,
    Clamp,
}

Comparison_Op :: enum u8 {
    Always = 0,
    Less,
    Equal,
    Less_Equal,
    Greater,
    Not_Equal,
    Greater_Equal,
    Never,
}

Texture_Format :: enum u8 {
    Invalid = 0,
    Swapchain,
    RGBA_F32,
    RGBA_U32,
    RGBA_S32,
    RGBA_F16,
    RGBA_U16,
    RGBA_S16,
    RGBA_U16_Norm,
    RGBA_S16_Norm,
    RG_F32,
    RG_U32,
    RG_S32,
    RG_U10_A_U2,
    RG_U10_A_U2_Norm,
    RG_F11_B_F10,
    RGBA_U8,
    RGBA_S8,
    RGBA_U8_Norm,
    RGBA_S8_Norm,
    RG_F16,
    RG_U16,
    RG_S16,
    RG_U16_Norm,
    RG_S16_Norm,
    R_F32,
    R_U32,
    R_S32,
    RG_U8,
    RG_S8,
    RG_U8_Norm,
    RG_S8_Norm,
    R_F16,
    R_U16,
    R_S16,
    R_U16_Norm,
    R_S16_Norm,
    R_U8,
    R_S8,
    R_S8_Norm,
    R_U8_Norm,
    Depth_F32,
    Depth_U24_Norm_S_U8,
    Depth_U16_Norm,
}

Vertex_Format :: enum u8 {
    Invalid = 0,
    U8,
    U8x2,
    U8x4,
    I8,
    I8x2,
    I8x4,
    U8_Norm,
    U8x2_Norm,
    U8x4_Norm,
    I8_Norm,
    I8x2_Norm,
    I8x4_Norm,
    U16,
    U16x2,
    U16x4,
    I16,
    I16x2,
    I16x4,
    U16_Norm,
    U16x2_Norm,
    U16x4_Norm,
    I16_Norm,
    I16x2_Norm,
    I16x4_Norm,
    F16,
    F16x2,
    F16x4,
    F32,
    F32x2,
    F32x3,
    F32x4,
    U32,
    U32x2,
    U32x3,
    U32x4,
    I32,
    I32x2,
    I32x3,
    I32x4,
    U10x3_U2_Norm,
}

make_sampler_desc :: proc(
    filter:         bit_set[Filter],
    bounds:         [3]Texture_Bounds = {.Wrap, .Wrap, .Wrap},
    mip_min:        f32 = 0,
    mip_max:        f32 = 10,
    mip_bias:       f32 = 0,
    max_aniso:      i32 = 1,
    comparison:     Comparison_Op = .Always,
) -> Sampler_Desc {
    return {
        filter = filter,
        bounds = bounds,
        mip_min = mip_min,
        mip_max = mip_max,
        mip_bias = mip_bias,
        max_aniso = u8(max_aniso),
        comparison = comparison,
    }
}



/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// MARK: General
//

// window: platform-specific window pointer. You may use platform.get_native_window_ptr(). Use nil for headless rendering.
init :: proc(state: ^State = nil, window: rawptr, allocator := context.allocator) -> bool {
    state := state

    if _state != nil {
        return true
    }

    if state == nil {
        state = new(State, allocator)
        state.state_allocator = allocator
    }

    _state = state
    _state.allocator = allocator
    _state.init_context = context

    if window != nil {
        _state.has_swapchain = true // not headless rendering
    }

    base.pool_clear(&_state.graphics_pipelines)
    base.pool_clear(&_state.compute_pipelines)
    base.pool_clear(&_state.resources)
    base.pool_clear(&_state.bind_layouts)
    base.pool_clear(&_state.bind_groups)
    base.pool_clear(&_state.shaders)

    if !_init(window) {
        return false
    }

    return true
}

shutdown :: proc() {
    if _state == nil {
        return
    }

    if _state.in_frame {
        panic("Invalid")
    }

    _shutdown()

    if _state.state_allocator != {} {
        free(_state, _state.state_allocator)
    }

    _state = nil
}

begin_frame :: proc() -> (ok: bool) {
    assert(_state != nil)
    assert(_state.init_done)
    assert(!_state.in_frame)
    assert(_state.encoder.mode == .None)
    _state.encoder = {}
    _state.in_frame = true
    if _state.has_swapchain {
        assert(_state.swapchain_size != 0, "Swapchain must be initialized. Call resize_swapchain().")
    }
    return _begin_frame()
}

end_frame :: proc(sync: bool = true, loc := #caller_location) {
    assert(_state != nil)
    assert(_state.init_done)
    assert(_state.in_frame)
    assert(_state.encoder.mode == .None)
    if _state.has_swapchain {
        assert(_state.swapchain_size != 0, "Swapchain must be initialized. Call resize_swapchain().")
    }
    _end_frame(sync)
    _state.in_frame = false
}



/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// MARK: Create
//
// Passing existing handle into the handle ptr arg re-creates the resource. Useful for reloading.
//

@(require_results)
make_graphics_pipeline_desc :: proc(
    ps:                 Shader_Handle,
    vs:                 Shader_Handle,
    color_formats:      []Texture_Format,
    bind_layouts:       []Bind_Layout_Handle = {},
    vertex_layouts:     []Vertex_Layout_Desc = {},
    blends:             []Blend_Desc = {},
    index_format:       Index_Format = .Invalid,
    raster:             Raster_Desc = RASTER_DEFAULT,
    depth:              Depth_Desc = DEPTH_NONE,
) -> (result: Graphics_Pipeline_Desc) {
    result = {
        ps = ps,
        vs = vs,
        index_format = index_format,
        raster = raster,
        depth = depth,
        bind_layouts = {},
        vertex_layouts = {},
        color_formats = {},
        blends = {},
    }

    for it, i in bind_layouts { result.bind_layouts[i] = it }
    for it, i in vertex_layouts { result.vertex_layouts[i] = it }
    for it, i in color_formats { result.color_formats[i] = it }
    for it, i in blends { result.blends[i] = it }

    return result
}


@(require_results)
make_graphics_pipeline_desc_from :: proc(
    base_desc:          Graphics_Pipeline_Desc,
    ps:                 Maybe(Shader_Handle) = nil,
    vs:                 Maybe(Shader_Handle) = nil,
    color_formats:      []Maybe(Texture_Format) = nil,
    bind_layouts:       []Maybe(Bind_Layout_Handle) = nil,
    vertex_layouts:     []Maybe(Vertex_Layout_Desc) = nil,
    blends:             []Maybe(Blend_Desc) = nil,
    index_format:       Maybe(Index_Format) = nil,
    raster:             Maybe(Raster_Desc) = nil,
    depth:              Maybe(Depth_Desc) = nil,
) -> (result: Graphics_Pipeline_Desc) {

    result = {
        raster              = raster.? or_else base_desc.raster,
        depth               = depth.? or_else base_desc.depth,
        ps                  = ps.? or_else base_desc.ps,
        vs                  = vs.? or_else base_desc.vs,
        index_format        = index_format.? or_else base_desc.index_format,

        blends              = base_desc.blends,
        color_formats       = base_desc.color_formats,
        bind_layouts        = base_desc.bind_layouts,
        vertex_layouts      = base_desc.vertex_layouts,
    }


    for it, i in bind_layouts   { v := it.? or_continue; result.bind_layouts[i] = v }
    for it, i in vertex_layouts { v := it.? or_continue; result.vertex_layouts[i] = v }
    for it, i in color_formats  { v := it.? or_continue; result.color_formats[i] = v }
    for it, i in blends         { v := it.? or_continue; result.blends[i] = v }

    return result
}


@(require_results)
make_compute_pipeline_desc :: proc(
    cs:         Shader_Handle,
    layouts:    [MAX_PIPELINE_BIND_GROUPS]Bind_Layout_Handle,
) -> (result: Compute_Pipeline_Desc) {
    assert(cs != {})
    result = {
        cs = cs,
        bind_layouts = layouts,
    }
    return result
}

@(require_results)
_find_free_or_destroy_existing :: proc(
    id:             base.Debug_ID,
    pool:           ^$T/base.Static_Pool($N, $D, $H),
    handle:         ^H,
    destroy_state:  proc(^D),
    loc             := #caller_location,
) -> (ok: bool) {
    assert(handle != nil)

    if handle^ == {} {
        handle^, ok = base.pool_find_free(pool^)
        if !ok {
            log.errorf("Failed to find an available %v: %s",
                typeid_of(H), base.format_debug_id(id, context.temp_allocator), location = loc)
            return false
        }
        return true
    }

    old, old_ok := base.pool_get(pool, handle^)
    if !old_ok {
        log.errorf("Failed to re-create invalid %v: %s",
            typeid_of(H), base.format_debug_id(id, context.temp_allocator), location = loc)
        return false
    }
    destroy_state(old)
    return true
}

/* Creates a binding layout used for bind groups and pipelines.

Each slot corresponds to one resource in your shader. The slot index
is based on it's index in the array.
The recommended approach on the shader side is to use slang parameter
blocks: https://docs.shader-slang.org/en/stable/parameter-blocks.html.
Parameter blocks work even when constant buffer data are mixed in with
regular resources or samplers.

Alternatively, you can use [[vk::binding()]] or HLSL register() to set
indices manually.

NOTE: currently there is no support for sparse bindings. You can use
multiple bind groups though.

*/
@(require_results)
create_bind_layout :: proc(
    handle:     ^Bind_Layout_Handle,
    desc:       Bind_Layout_Desc,
    name        := #caller_expression(handle),
    loc         := #caller_location,
) -> (ok: bool) {
    desc := desc
    assert(_state != nil)
    assert(_state.init_done)
    log.debugf("Creating bind_group layout '%s'", name)
    id := base.create_debug_id(name, loc)

    for &slot in desc {
        if slot.stages == {} {
            if _is_bind_layout_slot_rw(slot.kind) {
                slot.stages = {.Compute}
            } else {
                slot.stages = {.Vertex, .Pixel, .Compute}
            }
        }
    }

    validate_bind_layout_desc(id, desc, loc = loc)

    _find_free_or_destroy_existing(id, &_state.bind_layouts, handle, _destroy_bind_layout_state) or_return

    state := Bind_Layout_State{
        native = {},
        desc = desc,
        id = id,
    }

    state.native, ok = _create_bind_layout(id, desc)
    if !ok {
        log.errorf("Failed to create native bind_group layout: '%s'", name)
        return false
    }

    base.pool_set(&_state.bind_layouts, handle^, state) or_else base.panic_id(id, "Invalid state")
    return true
}

@(require_results)
create_bind_group :: proc(
    handle: ^Bind_Group_Handle,
    desc:   Bind_Group_Desc,
    name    := #caller_expression(handle),
    loc     := #caller_location,
) -> (ok: bool) {
    assert(_state != nil)
    assert(_state.init_done)
    log.debugf("Creating bind_group '%s'", name)
    id := base.create_debug_id(name, loc)

    validate_bind_group_desc(id, desc, loc = loc)
    _find_free_or_destroy_existing(id, &_state.bind_groups, handle, _destroy_bind_group_state) or_return

    state := Bind_Group_State{
        native = {},
        consts = {},
        consts_sizes = {},
        id = id,
    }

    state.native, ok = _create_bind_group(id, desc)
    if !ok {
        log.errorf("Failed to create native bind_group: '%s'", name)
        return false
    }

    for slot in desc.slots {
        res := _get_resource(slot.resource) or_continue
        if res.kind == .Constants {
            index := len(state.consts)
            append(&state.consts, slot.resource)
            state.consts_sizes[index] = u16(res.consts_desc.size)
            assert(state.consts_sizes[index] % CONSTANTS_ALIGN == 0)
        }
    }

    base.pool_set(&_state.bind_groups, handle^, state) or_else base.panic_id(id, "Invalid state")
    return true
}

@(require_results)
create_graphics_pipeline :: proc(
    handle: ^Graphics_Pipeline_Handle,
    desc:   Graphics_Pipeline_Desc,
    name    := #caller_expression(handle),
    loc     := #caller_location,
) -> (ok: bool) {
    assert(_state != nil)
    assert(_state.init_done)
    log.debugf("Creating graphics pipeline '%s'", name)
    id := base.create_debug_id(name, loc)

    validate_graphics_pipeline_desc(id, desc)
    _find_free_or_destroy_existing(id, &_state.graphics_pipelines, handle, _destroy_graphics_pipeline_state) or_return

    state := Graphics_Pipeline_State{
        native = {},
        desc = desc,
        id = id,
    }

    state.native, ok = _create_graphics_pipeline(id, desc)
    if !ok {
        log.errorf("Failed to create native graphics pipeline: '%s'", name)
        return false
    }

    base.pool_set(&_state.graphics_pipelines, handle^, state) or_else base.panic_id(id, "Invalid state")
    return true
}

@(require_results)
create_compute_pipeline :: proc(
    handle: ^Compute_Pipeline_Handle,
    desc:   Compute_Pipeline_Desc,
    name    := #caller_expression(handle),
    loc     := #caller_location,
) -> (ok: bool) {
    assert(_state != nil)
    assert(_state.init_done)
    log.debugf("Creating compute pipeline '%s'", name)
    id := base.create_debug_id(name, loc)

    validate_compute_pipeline_desc(id, desc, loc = loc)
    _find_free_or_destroy_existing(id, &_state.compute_pipelines, handle, _destroy_compute_pipeline_state) or_return

    state := Compute_Pipeline_State{
        native = {},
        id = id,
        desc = desc,
    }

    state.native, ok = _create_compute_pipeline(id, desc)
    if !ok {
        log.errorf("Failed to create native compute pipeline: '%s'", name)
        return false
    }

    base.pool_set(&_state.compute_pipelines, handle^, state) or_else base.panic_id(id, "Invalid state")
    return true
}

@(require_results)
create_shader :: proc(
    handle: ^Shader_Handle,
    data:   []byte,
    kind:   Shader_Kind,
    name    := #caller_expression(handle),
    loc     := #caller_location,
) -> (ok: bool) {
    assert(_state != nil)
    assert(_state.init_done)
    id := base.create_debug_id(name, loc)

    base.assert_id(id, kind != .Invalid)
    base.assert_id(id, len(data) > 0)

    _find_free_or_destroy_existing(id, &_state.shaders, handle, _destroy_shader_state) or_return

    state := Shader_State{
        kind = kind,
        id = id,
        native = {},
        data = slice.clone(data, _state.allocator),
    }

    state.native, ok = _create_shader(id, data = state.data, kind = kind)
    if !ok {
        log.errorf("failed to create a native shader")
        return false
    }

    base.pool_set(&_state.shaders, handle^, state) or_else base.panic_id(id, "Invalid state")
    return true
}

// MARK: Create Resources

@(require_results)
create_constants :: proc(
    handle: ^Resource_Handle,
    size:   i32, // Size of a single element, must be multiple of CONSTANTS_ALIGN
    num:    i32 = 1, // Lets you specify non zero offsets when setting a bind group.
    name    := #caller_expression(handle),
    loc     := #caller_location,
) -> (ok: bool) {
    assert(_state != nil)
    assert(_state.init_done)
    id := base.create_debug_id(name, loc)

    base.assert_id(id, size >= 1)
    base.assert_id(id, num >= 1)
    base.assert_id(id, size * num <= MAX_CONSTANT_BUFFER_SIZE)
    base.assert_id(id, size % CONSTANTS_ALIGN == 0)

    desc := Constants_Desc{
        size = size,
        num = num,
    }

    _find_free_or_destroy_existing(id, &_state.resources, handle, _destroy_resource_state) or_return

    state := Resource_State{
        kind = .Constants,
        desc = {consts_desc = desc},
        id = id,
        native = {},
    }

    state.native, ok = _create_constants(id, desc = desc)
    if !ok {
        log.errorf("Failed to create native constants")
        return false
    }

    base.pool_set(&_state.resources, handle^, state) or_else base.panic_id(id, "Invalid state")
    return true
}


// TODO: Mips to zero to gen?

@(require_results)
make_texture_desc :: proc "contextless" (
    format:             Texture_Format,
    size:               [3]i32,
    usage:              Usage = .Default,
    #any_int mips:      int = 1,
    flags:              bit_set[Texture_Flag] = {},
) -> (result: Texture_Desc) {
    return {
        format  = format,
        size    = size,
        usage   = usage,
        mips    = u8(mips),
        flags   = flags,
    }
}


@(require_results)
create_texture_2d :: proc(
    handle:             ^Resource_Handle,
    desc:               Texture_Desc,
    data:               []byte = nil,
    name                := #caller_expression(handle),
    loc                 := #caller_location,
) -> (ok: bool) {
    assert(_state != nil)
    assert(_state.init_done)
    log.debugf("Creating 2D %v texture %q with size %v", desc.format, name, desc.size)
    id := base.create_debug_id(name, loc)

    base.assert_id(id, desc.format != .Invalid)
    base.assert_id(id, desc.format != .Swapchain)
    base.assert_id(id, desc.size.x > 0)
    base.assert_id(id, desc.size.x <= MAX_TEXTURE_2D_SIZE)
    base.assert_id(id, desc.size.y > 0)
    base.assert_id(id, desc.size.y <= MAX_TEXTURE_2D_SIZE)
    base.assert_id(id, desc.size.z >= 1)
    base.assert_id(id, desc.size.z < MAX_TEXTURE_ARRAY_DEPTH)

    if .Render_Texture in desc.flags {
        base.assert_id(id, desc.size.z == 1)
        base.assert_id(id, desc.usage == .Default)
        base.assert_id(id, data == nil)
    }

    if desc.usage == .Immutable {
        base.assert_id(id, data != nil)
    }

    if desc.usage == .Staging {
        base.assert_id(id, .Render_Texture not_in desc.flags)
        base.assert_id(id, .RW_Resource not_in desc.flags)
        base.assert_id(id, data == nil)
        base.assert_id(id, get_texture_format_pixel_size(desc.format) != 0)
    }

    if is_texture_format_depth_stencil(desc.format) {
        base.assert_id(id, .Render_Texture in desc.flags)
    }

    if data != nil {
        base.assert_id(id, desc.mips == 1)
        base.assert_id(id, desc.size.z == 1)
        base.assert_id(id, len(data) == (int(desc.size.x * desc.size.y) * int(get_texture_format_pixel_size(desc.format))))
    }

    _find_free_or_destroy_existing(id, &_state.resources, handle, _destroy_resource_state) or_return

    state := Resource_State{
        kind = .Texture2D,
        desc = {tex_desc = desc},
        id = id,
        native = {},
    }

    state.native, ok = _create_texture_2d(id,
        desc = desc,
        data = data,
    )
    if !ok {
        log.error("Failed to create native resource")
        return false
    }

    base.pool_set(&_state.resources, handle^, state) or_else base.panic_id(id, "Invalid state")
    return true
}

@(require_results)
create_texture_3d :: proc(
    handle:             ^Resource_Handle,
    desc:               Texture_Desc,
    data:               []byte = nil,
    name                := #caller_expression(handle),
    loc                 := #caller_location,
) -> (ok: bool) {
    assert(_state != nil)
    assert(_state.init_done)
    log.debugf("Creating 3D texture: %s", name)
    id := base.create_debug_id(name, loc)

    base.assert_id(id, desc.format != .Invalid)
    base.assert_id(id, desc.format != .Swapchain)
    base.assert_id(id, !is_texture_format_depth_stencil(desc.format))
    base.assert_id(id, desc.usage != .Staging)
    base.assert_id(id, .Render_Texture not_in desc.flags)
    base.assert_id(id, desc.size.x > 0)
    base.assert_id(id, desc.size.x <= MAX_TEXTURE_3D_SIZE)
    base.assert_id(id, desc.size.y > 0)
    base.assert_id(id, desc.size.y <= MAX_TEXTURE_3D_SIZE)
    base.assert_id(id, desc.size.z >= 1)
    base.assert_id(id, desc.size.z <= MAX_TEXTURE_3D_SIZE)

    if desc.usage == .Immutable {
        base.assert_id(id, data != nil)
    }

    if data != nil {
        base.assert_id(id, desc.mips == 1)
        base.assert_id(id, len(data) == (int(desc.size.x * desc.size.y * desc.size.z) * int(get_texture_format_pixel_size(desc.format))))
    }

    _find_free_or_destroy_existing(id, &_state.resources, handle, _destroy_resource_state) or_return

    state := Resource_State{
        kind = .Texture3D,
        desc = {tex_desc = desc},
        id = id,
        native = {},
    }

    state.native, ok = _create_texture_3d(id,
        desc = desc,
        data = data,
    )
    if !ok {
        log.error("Failed to create native resource")
        return false
    }

    base.pool_set(&_state.resources, handle^, state) or_else base.panic_id(id, "Invalid state")
    return true
}

// Must set size or data.
@(require_results)
create_buffer :: proc(
    handle:             ^Resource_Handle,
    kind:               Buffer_Kind,
    #any_int stride:    int,
    #any_int size:      int = 0,
    usage:              Usage = .Default,
    data:               []u8 = nil,
    name                := #caller_expression(handle),
    loc                 := #caller_location,
) -> (ok: bool) {
    assert(_state != nil)
    assert(_state.init_done)
    id := base.create_debug_id(name, loc)

    size := size

    if size == 0 && data != nil {
        size = len(data)
    }

    log.debugf("Creating buffer %s of size %i bytes", name, size)

    base.assert_id(id, usage != .Staging)
    base.assert_id(id, stride > 0)
    base.assert_id(id, size > 0)
    base.assert_id(id, stride < 1024)
    base.assert_id(id, size < 1024 * 1024 * 256)
    base.assert_id(id, (size % stride) == 0)
    if kind != .Index {
        base.assert_id(id, stride >= 4)
        base.assert_id(id, stride % 4 == 0)
    }

    if usage == .Immutable {
        base.assert_id(id, data != nil)
        base.assert_id(id, len(data) > 0)
    }

    desc := Buffer_Desc{
        size = i32(size),
        stride = u16(stride),
        usage = usage,
        kind = kind,
    }

    _find_free_or_destroy_existing(id, &_state.resources, handle, _destroy_resource_state) or_return

    state := Resource_State{
        kind = .Buffer,
        desc = {buf_desc = desc},
        id = id,
        native = {},
    }

    state.native, ok = _create_buffer(id,
        desc = desc,
        data = data,
    )
    if !ok {
        log.error("Failed to create native resource")
        return false
    }

    base.pool_set(&_state.resources, handle^, state) or_else base.panic_id(id, "Invalid state")
    return true
}


resize_swapchain :: proc(window: rawptr, size: [2]i32) -> (ok: bool) {
    assert(_state != nil)
    assert(_state.init_done)
    assert(!_state.in_frame)
    assert(_state.has_swapchain, "Cannot resize swapchain in headless mode")
    assert(size.x > 0, "Swapchain must be non-zero width")
    assert(size.y > 0, "Swapchain must be non-zero height")
    if size == _state.swapchain_size {
        return true
    }
    _state.swapchain_size = size
    return _resize_swapchain(window, size)
}

// Recreates and clears the texture! Use purely as an util for keeping the old handle.
resize_texture :: proc(handle: ^Resource_Handle, size: [3]i32) -> (ok: bool) {
    assert(_state != nil)
    assert(_state.init_done)
    assert(!_state.in_frame)
    res, res_ok := _get_resource(handle^)
    if !res_ok {
        log.error("Invalid handle")
        return false
    }

    if res.kind != .Texture2D {
        log.error("Not a 2D texture")
        return false
    }

    if res.tex_desc.size == size {
        return true
    }

    desc := res.tex_desc
    desc.size = size
    return create_texture_2d(handle, desc = desc)
}



/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// MARK: Destroy
//

destroy :: proc {
    destroy_shader,
    destroy_resource,
    destroy_bind_group,
    destroy_bind_layout,
    destroy_graphics_pipeline,
    destroy_compute_pipeline,
}

destroy_shader :: proc(handle: Shader_Handle) -> bool {
    assert(_state != nil)
    assert(!_state.in_frame)
    state := base.pool_get(&_state.shaders, handle) or_return
    _destroy_shader_state(state)
    return base.pool_remove(&_state.shaders, handle)
}

destroy_resource :: proc(handle: Resource_Handle) -> bool {
    assert(_state != nil)
    assert(!_state.in_frame)
    state := base.pool_get(&_state.resources, handle) or_return
    _destroy_resource_state(state)
    return base.pool_remove(&_state.resources, handle)
}

destroy_bind_group :: proc(handle: Bind_Group_Handle) -> bool {
    assert(_state != nil)
    assert(!_state.in_frame)
    state := base.pool_get(&_state.bind_groups, handle) or_return
    _destroy_bind_group_state(state)
    return base.pool_remove(&_state.bind_groups, handle)
}

destroy_bind_layout :: proc(handle: Bind_Layout_Handle) -> bool {
    assert(_state != nil)
    assert(!_state.in_frame)
    state := base.pool_get(&_state.bind_layouts, handle) or_return
    _destroy_bind_layout_state(state)
    return base.pool_remove(&_state.bind_layouts, handle)
}

destroy_graphics_pipeline :: proc(handle: Graphics_Pipeline_Handle) -> bool {
    assert(_state != nil)
    assert(!_state.in_frame)
    state := base.pool_get(&_state.graphics_pipelines, handle) or_return
    _destroy_graphics_pipeline_state(state)
    return base.pool_remove(&_state.graphics_pipelines, handle)
}

destroy_compute_pipeline :: proc(handle: Compute_Pipeline_Handle) -> bool {
    assert(_state != nil)
    assert(!_state.in_frame)
    state := base.pool_get(&_state.compute_pipelines, handle) or_return
    _destroy_compute_pipeline_state(state)
    return base.pool_remove(&_state.compute_pipelines, handle)
}

_destroy_shader_state :: proc(state: ^Shader_State) {
    delete(state.data, _state.allocator)
    _destroy_shader(state^)
}

_destroy_resource_state :: proc(state: ^Resource_State) {
    _destroy_resource(state^)
}

_destroy_bind_group_state :: proc(state: ^Bind_Group_State) {
    _destroy_bind_group(state^)
}

_destroy_bind_layout_state :: proc(state: ^Bind_Layout_State) {
    _destroy_bind_layout(state^)
}

_destroy_graphics_pipeline_state :: proc(state: ^Graphics_Pipeline_State) {
    _destroy_graphics_pipeline(state^)
}

_destroy_compute_pipeline_state :: proc(state: ^Compute_Pipeline_State) {
    _destroy_compute_pipeline(state^)
}



////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// MARK: Actions
//

@(deferred_none = end_graphics_pass)
scope_graphics_pass :: proc(name: string, desc: Graphics_Pass_Desc, loc := #caller_location) -> bool {
    begin_graphics_pass(name, desc, loc = loc)
    return true
}

begin_graphics_pass :: proc(name: string, desc: Graphics_Pass_Desc, loc := #caller_location) {
    assert(_state != nil)
    assert(_state.in_frame)
    base.assert_id(_state.encoder.id, _state.encoder.mode == .None, "begin_pass/end_pass mismatch")
    id := base.create_debug_id(name, loc)
    validate_pass_desc(id, desc)
    _begin_graphics_pass(id, desc)
    _state.encoder = {
        mode = .Graphics,
        id = id,
        graphics_pipeline = {},
        graphics_pipeline_desc = {},
        graphics_pass_desc = desc,
    }

    size: [2]i32
    for col in desc.colors {
        if col.resource == SWAPCHAIN_HANDLE {
            size = _state.swapchain_size
            break
        }

        res := _get_resource(col.resource) or_continue
        base.assert_id(_state.encoder.id, res.kind == .Texture2D)
        size = res.tex_desc.size.xy
        break
    }

    base.assert_id(_state.encoder.id, size.x > 0)
    base.assert_id(_state.encoder.id, size.y > 0)
    _state.encoder.graphics_framebuffer_size = size

    set_scissor({0, 0}, _state.encoder.graphics_framebuffer_size)
}

end_graphics_pass :: proc() {
    assert(_state != nil)
    assert(_state.in_frame)
    base.assert_id(_state.encoder.id, _state.encoder.mode == .Graphics)
    _end_graphics_pass()
    base.destroy_debug_id(&_state.encoder.id)
    _state.encoder = {}
}

// constants_indices: specify index of which constant to use, per each bound constant buffer.
set_bind_group :: proc(#any_int slot: int, handle: Bind_Group_Handle, constants_indices: []u32 = nil) {
    assert(_state != nil)
    bind_group, bind_group_ok := _get_bind_group(handle)
    assert(bind_group_ok)
    base.assert_id(bind_group.id, _state.in_frame)
    base.assert_id(bind_group.id, _state.encoder.mode != .None)
    base.assert_id(bind_group.id, handle != {})
    base.assert_id(bind_group.id, slot >= 0)
    base.assert_id(bind_group.id, slot < MAX_PIPELINE_BIND_GROUPS)
    base.assert_id(bind_group.id, len(constants_indices) <= len(bind_group.consts), "Too many constants indices")

    for index, i in constants_indices {
        cbuf, cbuf_ok := _get_resource(bind_group.consts[i])
        base.assert_id(bind_group.id, cbuf_ok)
        base.assert_id(bind_group.id, cbuf.kind == .Constants)
        base.assert_id(bind_group.id, int(index) < int(cbuf.consts_desc.num), "Index out of bounds for constants")
    }

    offsets: [MAX_BIND_GROUP_CONSTANTS]u32

    for index, i in constants_indices {
        offsets[i] = index * u32(bind_group.consts_sizes[i])
        base.assert_id(bind_group.id, offsets[i] % CONSTANTS_ALIGN == 0)
    }

    _set_bind_group(
        slot = slot,
        bind_group = bind_group,
        constants_offsets = offsets[:len(bind_group.consts)],
    )
}

set_vertex_buffer :: proc(slot: int, handle: Resource_Handle, #any_int offset: int = 0) {
    assert(_state != nil)
    buf, buf_ok := _get_resource(handle)
    assert(buf_ok)
    base.assert_id(buf.id, _state.in_frame)
    base.assert_id(buf.id, _state.encoder.mode == .Graphics)
    base.assert_id(buf.id, handle != {})
    base.assert_id(buf.id, buf.kind == .Buffer)
    _set_vertex_buffer(slot, buf, offset)
}

set_index_buffer :: proc(handle: Resource_Handle, format: Index_Format, #any_int offset: int = 0) {
    assert(_state != nil)
    buf, buf_ok := _get_resource(handle)
    assert(buf_ok)
    base.assert_id(buf.id, _state.in_frame)
    base.assert_id(buf.id, _state.encoder.mode == .Graphics)
    base.assert_id(buf.id, handle != {})
    base.assert_id(buf.id, format != .Invalid)
    base.assert_id(buf.id, buf.kind == .Buffer)
    _state.encoder.graphics_index_format = format
    _set_index_buffer(buf, format, offset)
}

set_graphics_pipeline :: proc(handle: Graphics_Pipeline_Handle, loc := #caller_location) {
    assert(_state != nil)
    if _state.encoder.graphics_pipeline == handle {
        return
    }

    pip, pip_ok := _get_graphics_pipeline(handle)
    if !pip_ok {
        log.error("Invalid handle:", handle, location = loc)
        return
    }

    base.assert_id(pip.id, _state.in_frame)
    base.assert_id(pip.id, _state.encoder.mode == .Graphics)

    validate_graphics_pipeline_desc(pip.id, pip.desc)
    validate_graphics_pipeline_for_pass(pip.id, pip.desc, _state.encoder.graphics_pass_desc)

    _state.encoder.graphics_pipeline = handle
    _state.encoder.graphics_pipeline_desc = pip.desc
    _set_graphics_pipeline(pip)
}

@(deferred_none = end_compute_pass)
scope_compute_pass :: proc(name: string, loc := #caller_location) -> bool {
    begin_compute_pass(name, loc=loc)
    return true
}

begin_compute_pass :: proc(name: string, loc := #caller_location) {
    assert(_state != nil)
    assert(_state.in_frame)
    assert(_state.encoder.mode == .None, "begin_compute_pass/end_compute_pass mismatch")
    id := base.create_debug_id(name, loc)
    _begin_compute_pass(id)
    _state.encoder = {
        mode = .Compute,
        id = id,
    }
}

end_compute_pass :: proc() {
    assert(_state != nil)
    assert(_state.in_frame)
    base.assert_id(_state.encoder.id, _state.encoder.mode == .Compute)
    _end_compute_pass()
    _state.encoder = {}
}

set_compute_pipeline :: proc(handle: Compute_Pipeline_Handle) {
    assert(_state != nil)
    assert(_state.in_frame)
    pip, pip_ok := _get_compute_pipeline(handle)

    if !pip_ok {
        log.error("Invalid handle:", handle)
        return
    }

    validate_compute_pipeline_desc(pip.id, pip.desc)

    _state.encoder.compute_pipeline = handle
    _state.encoder.compute_pipeline_desc = pip.desc
    _set_compute_pipeline(pip)
}

update_constants :: proc(handle: Resource_Handle, data: []byte, loc := #caller_location) {
    assert(_state != nil)
    assert(_state.encoder.mode == .None, "You must do all constant updates before rendering", loc = loc)

    res, res_ok := _get_resource(handle)
    if !res_ok {
        log.error("Invalid handle:", handle)
        return
    }

    base.assert_id(res.id, res.kind == .Constants, loc = loc)
    base.assert_id(res.id, len(data) == int(res.consts_desc.size) * int(res.consts_desc.num), loc = loc)

    _update_constants(res, data)
}

// "buffers" can be multiple separate slices of CPU memory, written consecutively to the GPU memory.
// Written range is [offset : offset + sum_of_all_buffer_sizes].
// This way the backend can sometimes more efficiently copy the data to the native buffer,
// compared to always allocating a temp buffer to combine the writes.
update_buffer :: proc(handle: Resource_Handle, offset := 0, buffers: ..[]byte, loc := #caller_location) -> bool {
    assert(_state != nil)

    res, res_ok := _get_resource(handle)
    if !res_ok {
        log.error("Invalid handle:", handle)
        return false
    }

    base.assert_id(res.id, _state.encoder.mode == .None, "You must do all buffer updates outside passes", loc = loc)

    if len(buffers) == 0 {
        return false
    }

    total_len := 0
    for buf in buffers {
        total_len += len(buf)
    }

    base.assert_id(res.id, res.kind == .Buffer, loc = loc)
    base.assert_id(res.id, total_len <= int(res.buf_desc.size), loc = loc)
    base.assert_id(res.id, res.buf_desc.usage != .Immutable, loc = loc)
    if res.buf_desc.usage == .Dynamic {
        base.assert_id(res.id, offset == 0, "Dynamic buffers must be written in one go")
    }

    _update_buffer(res, offset, buffers)
    return true
}

// Writes new contents into 2D textures, 2D texture arrays or 3D textures.
// size[i]==0 means whole axis.
update_texture :: proc(handle: Resource_Handle, data: []byte, size: [3]i32 = 0, offset: [3]i32 = 0) -> bool {
    size := size

    assert(_state != nil)
    assert(_state.encoder.mode == .None, "You must do all texture updates before rendering")

    res, res_ok := _get_resource(handle)
    if !res_ok {
        log.error("Invalid handle:", handle)
        return false
    }

    base.assert_id(res.id, res.kind == .Texture2D || res.kind == .Texture3D)
    for &x, i in size {
        if x == 0 {
            x = res.tex_desc.size[i]
        }
    }

    pixel_bytes := get_texture_format_pixel_size(res.tex_desc.format)

    base.assert_id(res.id, offset.x >= 0 && offset.y >= 0 && offset.z >= 0)
    base.assert_id(res.id, size.x > 0 && size.y > 0 && size.z > 0)
    base.assert_id(res.id, offset.x + size.x <= res.tex_desc.size.x)
    base.assert_id(res.id, offset.y + size.y <= res.tex_desc.size.y)
    base.assert_id(res.id, offset.z + size.z <= res.tex_desc.size.z)
    base.assert_id(res.id, len(data) == int(size.x * size.y * size.z) * pixel_bytes)

    _update_texture(res, data = data, size = size, offset = offset)
    return true
}

// offsets are measured in elements, not bytes
draw_non_indexed :: proc(
    #any_int vertex_num: int,
    #any_int instance_num: int = 1,
    #any_int vertex_offset: int = 0,
    #any_int instance_offset: int = 0,
) {
    assert(_state != nil)
    assert(_state.in_frame)
    assert(_state.encoder.mode == .Graphics)
    assert(_state.encoder.graphics_pipeline != {})
    assert(_state.encoder.graphics_pipeline_desc.topo != .Invalid)
    assert(_state.encoder.graphics_pipeline_desc.vs != {})
    assert(_state.encoder.graphics_pipeline_desc.ps != {})
    assert(vertex_num > 0)
    assert(instance_num > 0)
    _draw_non_indexed(
        vertex_num = vertex_num,
        instance_num = instance_num,
        vertex_offset = vertex_offset,
        instance_offset = instance_offset,
    )
}

// offsets are measured in elements, not bytes
draw_indexed :: proc(
    #any_int index_num: int,
    #any_int instance_num: int = 1,
    #any_int index_offset: int = 0,
    #any_int vertex_offset: int = 0,
    #any_int instance_offset: int = 0,
) {
    assert(_state != nil)
    assert(_state.in_frame)
    assert(_state.encoder.mode == .Graphics)
    assert(_state.encoder.graphics_pipeline_desc.vs != {})
    assert(_state.encoder.graphics_pipeline_desc.ps != {})
    assert(_state.encoder.graphics_index_format != .Invalid)
    assert(index_num > 0)
    assert(instance_num > 0)
    _draw_indexed(
        index_num = index_num,
        instance_num = instance_num,
        index_offset = index_offset,
        vertex_offset = vertex_offset,
        instance_offset = instance_offset,
    )
}

dispatch_compute :: proc(size: [3]i32) {
    assert(_state != nil)
    assert(_state.in_frame)
    assert(_state.encoder.mode == .Compute)
    assert(size.x > 0 && size.x < MAX_DISPATCH_SIZE)
    assert(size.y > 0 && size.y < MAX_DISPATCH_SIZE)
    assert(size.z > 0 && size.z < MAX_DISPATCH_SIZE)
    _dispatch_compute(size)
}

copy_texture :: proc(dst_handle: Resource_Handle, src_handle: Resource_Handle) -> bool {
    assert(_state != nil)
    assert(_state.in_frame)
    dst_res, dst_res_ok := _get_resource(dst_handle)
    src_res, src_res_ok := _get_resource(src_handle)
    if !dst_res_ok || !src_res_ok {
        return false
    }

    assert(_state.encoder.mode == .None)
    base.assert_id(dst_res.id, dst_res.kind == .Texture2D)
    base.assert_id(dst_res.id, dst_res.tex_desc.size == src_res.tex_desc.size)
    base.assert_id(dst_res.id, dst_res.tex_desc.format == src_res.tex_desc.format)
    base.assert_id(src_res.id, src_res.kind == .Texture2D)
    base.assert_id(dst_res.id, dst_res.tex_desc.usage == .Staging)

    return _copy_texture(dst = dst_res, src = src_res)
}

map_texture :: proc(handle: Resource_Handle) -> (Mapped_Data, bool) {
    assert(_state != nil)
    res, res_ok := _get_resource(handle)
    if !res_ok {
        return {}, false
    }
    base.assert_id(res.id, !_state.in_frame)
    base.assert_id(res.id, _state.encoder.mode == .None)
    base.assert_id(res.id, res.kind == .Texture2D)
    return _map_texture(res)
}

unmap_texture :: proc(handle: Resource_Handle) -> bool {
    assert(_state != nil)
    res, res_ok := _get_resource(handle)
    if !res_ok {
        return false
    }
    base.assert_id(res.id, !_state.in_frame)
    base.assert_id(res.id, _state.encoder.mode == .None)
    base.assert_id(res.id, res.kind == .Texture2D)
    return _unmap_texture(res)
}

set_scissor :: proc(min: [2]i32, max: [2]i32) {
    assert(_state != nil)
    assert(_state.in_frame)
    assert(_state.encoder.mode == .Graphics)
    _set_scissor(
        min = {
            clamp(min.x, 0, _state.encoder.graphics_framebuffer_size.x),
            clamp(min.y, 0, _state.encoder.graphics_framebuffer_size.y),
        },
        max = {
            clamp(max.x, 0, _state.encoder.graphics_framebuffer_size.x),
            clamp(max.y, 0, _state.encoder.graphics_framebuffer_size.y),
        },
    )
}



/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// MARK: Getters
//

get_buffer_size :: proc(handle: Resource_Handle) -> (result: int, ok: bool) #optional_ok {
    result = -1
    res := _get_resource(handle) or_return
    if res.kind != .Buffer {
        return result, false
    }
    return int(res.buf_desc.size), true
}

get_resource_kind :: proc(handle: Resource_Handle) -> (result: Resource_Kind, ok: bool) #optional_ok {
    if handle == SWAPCHAIN_HANDLE {
        return .Texture2D, true
    }
    res := _get_resource(handle) or_return
    return res.kind, true
}

get_texture_format :: proc(handle: Resource_Handle) -> (result: Texture_Format, ok: bool) #optional_ok {
    if handle == SWAPCHAIN_HANDLE {
        return .Swapchain, true
    }
    res := _get_resource(handle) or_return
    if res.kind != .Texture2D && res.kind != .Texture3D {
        return .Invalid, false
    }
    return res.tex_desc.format, true
}



/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// MARK: Validation
//

validate_pass_desc :: proc(id: base.Debug_ID, desc: Graphics_Pass_Desc, loc := #caller_location) {
    num_colors := 0
    resolution: [2]i32

    for color in desc.colors {
        if color.resource == {} {
            break
        }
        num_colors += 1
    }

    for color, i in desc.colors {
        if i >= num_colors {
            base.assert_id(id, color == {}, loc = loc)
            continue
        }

        if color.resource == SWAPCHAIN_HANDLE {
            resolution = _state.swapchain_size
            continue
        }

        res, res_ok := _get_resource(color.resource)
        base.assert_id(id, res_ok, loc = loc)

        #partial switch res.kind {
        case .Texture2D:
        case:
            base.assert_id(id, false, loc = loc)
        }

        if resolution == {} {
            resolution = res.tex_desc.size.xy
        } else {
            base.assert_id(id, res.tex_desc.size.xy == resolution, loc = loc)
        }
    }

    if desc.depth.resource != {} {
        res, res_ok := _get_resource(desc.depth.resource)
        base.assert_id(id, res_ok, loc = loc)
        base.assert_id(id, res.kind == .Texture2D, loc = loc)
        base.assert_id(id, res.tex_desc.size.xy == resolution, loc = loc)
    }

    if desc.depth == {} {
        base.assert_id(id, num_colors > 0, loc = loc)
    }
}

validate_bind_layout_desc :: proc(id: base.Debug_ID, desc: Bind_Layout_Desc, loc := #caller_location) {
    base.assert_id(id, len(desc) > 0, "Bind_Group layout must not be empty", loc = loc)

    for slot in desc {
        base.assert_id(id, .Invalid not_in slot.stages, "Bind_Group layout slot has an invalid shader stage", loc = loc)

        if _is_bind_layout_slot_rw(slot.kind) {
            base.assert_id(id, slot.stages != {}, "RW bind_group layout slot must specify its shader stages explicitly", loc = loc)
            base.assert_id(id, .Vertex not_in slot.stages, "RW bind_group layout slot cannot be visible to the vertex stage", loc = loc)
        }

        if _bind_layout_slot_requires_format(slot.kind) {
            base.assert_id(id, slot.format != .Invalid, "RW texture bind_group layout slot requires a format", loc = loc)
            base.assert_id(id, !is_texture_format_depth_stencil(slot.format), "RW texture bind_group layout slot cannot use a depth format", loc = loc)
        } else {
            base.assert_id(id, slot.format == .Invalid, "Only RW texture bind_group layout slots may set a format", loc = loc)
        }
    }
}

validate_bind_group_desc :: proc(id: base.Debug_ID, desc: Bind_Group_Desc, loc := #caller_location) {
    layout, layout_ok := _get_bind_layout(desc.layout)
    base.assert_id(id, layout_ok, "Bind_Group reference an invalid layout", loc = loc)

    // A bind group must fill exactly the slots declared by its layout, no more, no less.
    base.assert_id(id, len(desc.slots) == len(layout.desc), "Bind_Group must fill exactly the layout's slots", loc = loc)

    for slot, i in desc.slots {
        layout_slot := layout.desc[i]

        if layout_slot.kind == .Sampler {
            base.assert_id(id, slot.resource == {}, "A sampler slot must not bind a resource", loc = loc)
        } else {
            base.assert_id(id, slot.resource != {}, "A resource slot must bind a resource", loc = loc)
            base.assert_id(id, slot.sampler == {}, "A resource slot must not bind a sampler", loc = loc)

            res, res_ok := _get_resource(slot.resource)
            base.assert_id(id, res_ok, "Bind_Group slot references an invalid resource", loc = loc)
            base.assert_id(id, res.kind == _bind_layout_slot_resource_kind(layout_slot.kind), "Bound resource kind does not match the layout slot", loc = loc)
        }
    }
}


validate_graphics_pipeline_desc :: proc(id: base.Debug_ID, desc: Graphics_Pipeline_Desc, loc := #caller_location) {
    base.assert_id(id, desc.topo != .Invalid, loc = loc)
    base.assert_id(id, desc.fill != .Invalid, loc = loc)
    base.assert_id(id, desc.cull != .Invalid, loc = loc)
    base.assert_id(id, desc.ps != {}, loc = loc)
    base.assert_id(id, desc.vs != {}, loc = loc)

    vs_res, vs_ok := _get_shader(desc.vs)
    ps_res, ps_ok := _get_shader(desc.ps)

    base.assert_id(id, vs_ok, "Vertex stage must have an assigned shader", loc = loc)
    base.assert_id(id, ps_ok, "Pixel stage must have an assigned shader", loc = loc)

    base.assert_id(id, vs_res.kind == .Vertex, "Shader bound to vertex stage must be a vertex shader", loc = loc)
    base.assert_id(id, ps_res.kind == .Pixel, "Shader bound to pixel stage must be a pixel shader", loc = loc)

    base.assert_id(id, len(desc.color_formats) != 0 || desc.depth.format != {}, loc = loc)

    depth_params_set := desc.depth.write != {} ||
        desc.depth.bias != {} ||
        desc.depth.comparison != {}

    if desc.depth.format == .Invalid {
        base.assert_id(id, !depth_params_set, loc = loc)
    }

    if depth_params_set {
        base.assert_id(id, desc.depth.format != .Invalid, loc = loc)
    }

    num_colors := 0
    for col in desc.color_formats {
        if col == .Invalid {
            break
        }
        num_colors += 1
    }

    for col, i in desc.color_formats {
        if i >= num_colors {
            base.assert_id(id, col == {}, loc = loc)
        }
        base.assert_id(id, !is_texture_format_depth_stencil(col), loc = loc)
    }

    if desc.depth.format == .Invalid {
        base.assert_id(id, desc.depth.bias == 0, loc = loc)
        base.assert_id(id, desc.depth.comparison == {}, loc = loc)
        base.assert_id(id, desc.depth.write == false, loc = loc)
    } else {
        base.assert_id(id, is_texture_format_depth_stencil(desc.depth.format), loc = loc)
    }
}

validate_graphics_pipeline_for_pass :: proc(id: base.Debug_ID, pip: Graphics_Pipeline_Desc, pass: Graphics_Pass_Desc, loc := #caller_location) {
    for col, i in pass.colors {
        if col.resource == SWAPCHAIN_HANDLE {
            base.assert_id(id, pip.color_formats[i] == .Swapchain, loc = loc)
        } else {
            _, res_ok := _get_resource(col.resource)
            if res_ok {
                base.assert_id(id, pip.color_formats[i] != .Invalid, loc = loc)
            } else {
                base.assert_id(id, pip.color_formats[i] == .Invalid, loc = loc)
            }
        }
    }

    _, depth_ok := _get_resource(pass.depth.resource)
    if depth_ok {
        base.assert_id(id, is_texture_format_depth_stencil(pip.depth.format), loc = loc)
    } else {
        base.assert_id(id, pip.depth.format == .Invalid, loc = loc)
    }
}

validate_compute_pipeline_desc :: proc(id: base.Debug_ID, desc: Compute_Pipeline_Desc, loc := #caller_location) {
    sh, sh_ok := _get_shader(desc.cs)
    base.assert_id(id, sh_ok, loc = loc)
    base.assert_id(id, sh.kind == .Compute, loc = loc)
}



/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// MARK: Internal
//

@(require_results)
_get_graphics_pipeline :: proc(handle: Graphics_Pipeline_Handle) -> (^Graphics_Pipeline_State, bool) {
    return base.pool_get(&_state.graphics_pipelines, handle)
}

@(require_results)
_get_compute_pipeline :: proc(handle: Compute_Pipeline_Handle) -> (^Compute_Pipeline_State, bool) {
    return base.pool_get(&_state.compute_pipelines, handle)
}

@(require_results)
_get_resource :: proc(handle: Resource_Handle) -> (^Resource_State, bool) {
    return base.pool_get(&_state.resources, handle)
}

@(require_results)
_get_shader :: proc(handle: Shader_Handle) -> (^Shader_State, bool) {
    return base.pool_get(&_state.shaders, handle)
}

@(require_results)
_get_bind_layout :: proc(handle: Bind_Layout_Handle) -> (^Bind_Layout_State, bool) {
    return base.pool_get(&_state.bind_layouts, handle)
}

@(require_results)
_get_bind_group :: proc(handle: Bind_Group_Handle) -> (^Bind_Group_State, bool) {
    return base.pool_get(&_state.bind_groups, handle)
}

@(require_results)
_combine_buffer_writes_temp :: proc(buffers: [][]byte, size_align: int) -> (result: []byte) {
    assert(size_align >= 1)
    if len(buffers) == 1 && len(buffers[0]) %% size_align == 0 {
        return buffers[0]
    }

    sum_len := 0
    for buf in buffers {
        sum_len += len(buf)
    }

    size := runtime.align_forward(sum_len, size_align)
    assert(size %% size_align == 0)

    result = runtime.make_aligned([]byte, size, 4096, context.temp_allocator)

    write_ptr := uintptr(raw_data(result))
    for buf in buffers {
        runtime.mem_copy_non_overlapping(rawptr(write_ptr), raw_data(buf), len(buf))
        write_ptr += uintptr(len(buf))
    }

    return result
}


////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// MARK: Misc
//

_depth_enable :: proc(comp: Comparison_Op, write: bool) -> bool {
    return comp != .Always || write
}

@(require_results)
_is_bind_layout_slot_rw :: proc(kind: Bind_Layout_Slot_Kind) -> bool {
    #partial switch kind {
    case .RW_Resource_Buffer,
        .RW_Resource_Texture_2D,
        .RW_Resource_Texture_2D_Array,
        .RW_Resource_Texture_3D:
        return true
    }
    return false
}

@(require_results)
_bind_layout_slot_requires_format :: proc(kind: Bind_Layout_Slot_Kind) -> bool {
    #partial switch kind {
    case .RW_Resource_Texture_2D,
        .RW_Resource_Texture_2D_Array,
        .RW_Resource_Texture_3D:
        return true
    }
    return false
}

@(require_results)
_bind_layout_slot_resource_kind :: proc(kind: Bind_Layout_Slot_Kind) -> Resource_Kind {
    switch kind {
    case .Sampler:      return .Invalid
    case .Constants:    return .Constants

    case .Resource_Buffer, .RW_Resource_Buffer:
        return .Buffer

    case .Resource_Texture_2D,
        .Resource_Texture_2D_Array,
        .RW_Resource_Texture_2D,
        .RW_Resource_Texture_2D_Array:
        return .Texture2D

    case .Resource_Texture_3D, .RW_Resource_Texture_3D:
        return .Texture3D
    }
    return .Invalid
}

@(require_results)
is_texture_format_depth_stencil :: proc(format: Texture_Format) -> bool {
    #partial switch format {
    case
        .Depth_F32,
        .Depth_U16_Norm,
        .Depth_U24_Norm_S_U8:
        return true
    }
    return false
}

@(require_results)
get_texture_format_num_channels :: proc(format: Texture_Format) -> int {
    switch format {
    case .Invalid:              return 0
    case .Swapchain:            return 4
    case .RGBA_F32:             return 4
    case .RGBA_U32:             return 4
    case .RGBA_S32:             return 4
    case .RGBA_F16:             return 4
    case .RGBA_U16:             return 4
    case .RGBA_S16:             return 4
    case .RGBA_U16_Norm:        return 4
    case .RGBA_S16_Norm:        return 4
    case .RG_F32:               return 2
    case .RG_U32:               return 2
    case .RG_S32:               return 2
    case .RG_U10_A_U2:          return 3
    case .RG_U10_A_U2_Norm:     return 3
    case .RG_F11_B_F10:         return 3
    case .RGBA_U8:              return 4
    case .RGBA_S8:              return 4
    case .RGBA_U8_Norm:         return 4
    case .RGBA_S8_Norm:         return 4
    case .RG_F16:               return 2
    case .RG_U16:               return 2
    case .RG_S16:               return 2
    case .RG_U16_Norm:          return 2
    case .RG_S16_Norm:          return 2
    case .R_F32:                return 1
    case .R_U32:                return 1
    case .R_S32:                return 1
    case .RG_U8:                return 2
    case .RG_S8:                return 2
    case .RG_U8_Norm:           return 2
    case .RG_S8_Norm:           return 2
    case .R_F16:                return 1
    case .R_U16:                return 1
    case .R_S16:                return 1
    case .R_U16_Norm:           return 1
    case .R_S16_Norm:           return 1
    case .R_U8:                 return 1
    case .R_S8:                 return 1
    case .R_S8_Norm:            return 1
    case .R_U8_Norm:            return 1
    case .Depth_F32:            return 1
    case .Depth_U24_Norm_S_U8:  return 2
    case .Depth_U16_Norm:       return 1
    }
    assert(false)
    return 0
}

@(require_results)
get_texture_format_pixel_size :: proc(format: Texture_Format) -> int {
    switch format {
    case .Invalid:              return 0
    case .Swapchain:            return 0
    case .RGBA_F32:             return 4 * 4
    case .RGBA_U32:             return 4 * 4
    case .RGBA_S32:             return 4 * 4
    case .RGBA_F16:             return 4 * 2
    case .RGBA_U16:             return 4 * 2
    case .RGBA_S16:             return 4 * 2
    case .RGBA_U16_Norm:        return 4 * 2
    case .RGBA_S16_Norm:        return 4 * 2
    case .RG_F32:               return 2 * 4
    case .RG_U32:               return 2 * 4
    case .RG_S32:               return 2 * 4
    case .RG_U10_A_U2:          return 4
    case .RG_U10_A_U2_Norm:     return 4
    case .RG_F11_B_F10:         return 4
    case .RGBA_U8:              return 4 * 1
    case .RGBA_S8:              return 4 * 1
    case .RGBA_U8_Norm:         return 4 * 1
    case .RGBA_S8_Norm:         return 4 * 1
    case .RG_F16:               return 2 * 2
    case .RG_U16:               return 2 * 2
    case .RG_S16:               return 2 * 2
    case .RG_U16_Norm:          return 2 * 2
    case .RG_S16_Norm:          return 2 * 2
    case .R_F32:                return 1 * 4
    case .R_U32:                return 1 * 4
    case .R_S32:                return 1 * 4
    case .RG_U8:                return 2 * 1
    case .RG_S8:                return 2 * 1
    case .RG_U8_Norm:           return 2 * 1
    case .RG_S8_Norm:           return 2 * 1
    case .R_F16:                return 1 * 2
    case .R_U16:                return 1 * 2
    case .R_S16:                return 1 * 2
    case .R_U16_Norm:           return 1 * 2
    case .R_S16_Norm:           return 1 * 2
    case .R_U8:                 return 1
    case .R_S8:                 return 1
    case .R_S8_Norm:            return 1
    case .R_U8_Norm:            return 1
    case .Depth_F32:            return 1 * 4
    case .Depth_U24_Norm_S_U8:  return 4
    case .Depth_U16_Norm:       return 1 * 2
    }
    assert(false)
    return 0
}

get_vertex_format_size :: proc(format: Vertex_Format) -> int {
    switch format {
    case .Invalid:
        assert(false)
    case .U8:            return size_of(u8)
    case .U8x2:          return size_of(u8) * 2
    case .U8x4:          return size_of(u8) * 4
    case .I8:            return size_of(i8)
    case .I8x2:          return size_of(i8) * 2
    case .I8x4:          return size_of(i8) * 4
    case .U8_Norm:       return size_of(u8)
    case .U8x2_Norm:     return size_of(u8) * 2
    case .U8x4_Norm:     return size_of(u8) * 4
    case .I8_Norm:       return size_of(i8)
    case .I8x2_Norm:     return size_of(i8) * 2
    case .I8x4_Norm:     return size_of(i8) * 4
    case .U16:           return size_of(u16)
    case .U16x2:         return size_of(u16) * 2
    case .U16x4:         return size_of(u16) * 4
    case .I16:           return size_of(i16)
    case .I16x2:         return size_of(i16) * 2
    case .I16x4:         return size_of(i16) * 4
    case .U16_Norm:      return size_of(u16)
    case .U16x2_Norm:    return size_of(u16) * 2
    case .U16x4_Norm:    return size_of(u16) * 4
    case .I16_Norm:      return size_of(i16)
    case .I16x2_Norm:    return size_of(i16) * 2
    case .I16x4_Norm:    return size_of(i16) * 4
    case .F16:           return size_of(f16)
    case .F16x2:         return size_of(f16) * 2
    case .F16x4:         return size_of(f16) * 4
    case .F32:           return size_of(f32)
    case .F32x2:         return size_of(f32) * 2
    case .F32x3:         return size_of(f32) * 3
    case .F32x4:         return size_of(f32) * 4
    case .U32:           return size_of(u32)
    case .U32x2:         return size_of(u32) * 2
    case .U32x3:         return size_of(u32) * 3
    case .U32x4:         return size_of(u32) * 4
    case .I32:           return size_of(i32)
    case .I32x2:         return size_of(i32) * 2
    case .I32x3:         return size_of(i32) * 3
    case .I32x4:         return size_of(i32) * 4
    case .U10x3_U2_Norm: return 4
    }
    assert(false)
    return 0
}
