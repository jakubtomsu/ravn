#+vet explicit-allocators shadowing style unused
package ravn_gpu

import "base:runtime"
import "../base"

_ :: runtime
_ :: base

// Dummy backend for testing.
// Everything *must compile* on all targets, but won't run (by design)
// This can be a starting point when writing a new backend from scratch.

when BACKEND == .Dummy {

    _State :: struct { _: u8 }
    _Graphics_Pipeline_State :: struct { _: u8 }
    _Compute_Pipeline_State :: struct { _: u8 }
    _Shader_State :: struct { _: u8 }
    _Resource_State :: struct { _: u8 }
    _Bind_Layout_State :: struct { _: u8 }
    _Bind_Group_State :: struct { _: u8 }

    dummy :: proc() -> ! {
        panic("Error: dummy GPU backend")
    }

    @(require_results) _init :: proc(native_window: rawptr) -> bool { dummy() }
    _shutdown :: proc() { dummy() }
    @(require_results) _begin_frame :: proc() -> bool { dummy() }
    _end_frame :: proc(sync: bool) { dummy() }
    @(require_results) _resize_swapchain :: proc(window: rawptr, size: [2]i32) -> (ok: bool) { dummy() }

    @(require_results) _create_bind_layout :: proc(id: base.Debug_ID, desc: Bind_Layout_Desc) -> (result: _Bind_Layout_State, ok: bool) { dummy() }
    @(require_results) _create_bind_group :: proc(id: base.Debug_ID, desc: Bind_Group_Desc) -> (result: _Bind_Group_State, ok: bool) { dummy() }
    @(require_results) _create_graphics_pipeline :: proc(id: base.Debug_ID, desc: Graphics_Pipeline_Desc) -> (result: _Graphics_Pipeline_State, ok: bool) { dummy() }
    @(require_results) _create_compute_pipeline :: proc(id: base.Debug_ID, desc: Compute_Pipeline_Desc) -> (result: _Compute_Pipeline_State, ok: bool) { dummy() }
    @(require_results) _create_constants :: proc(id: base.Debug_ID, desc: Constants_Desc) -> (result: _Resource_State, ok: bool) { dummy() }
    @(require_results) _create_shader :: proc(id: base.Debug_ID, data: []u8, kind: Shader_Kind) -> (result: _Shader_State, ok: bool) { dummy() }
    @(require_results) _create_texture_2d :: proc(id: base.Debug_ID, desc: Texture_Desc, data: []byte) -> (result: _Resource_State, ok: bool) { dummy() }
    @(require_results) _create_texture_3d :: proc(id: base.Debug_ID, desc: Texture_Desc, data: []byte) -> (result: _Resource_State, ok: bool) { dummy() }
    @(require_results) _create_buffer :: proc(id: base.Debug_ID, desc: Buffer_Desc, data: []u8) -> (result: _Resource_State, ok: bool) { dummy() }

    _destroy_shader :: proc(state: Shader_State) { dummy() }
    _destroy_resource :: proc(state: Resource_State) { dummy() }
    _destroy_bind_group :: proc(state: Bind_Group_State) { dummy() }
    _destroy_bind_layout :: proc(state: Bind_Layout_State) { dummy() }
    _destroy_graphics_pipeline :: proc(state: Graphics_Pipeline_State) { dummy() }
    _destroy_compute_pipeline :: proc(state: Compute_Pipeline_State) { dummy() }

    _request_texture_readback :: proc(res: ^Resource_State) -> bool { dummy() }
    _get_texture_readback :: proc(allocator: runtime.Allocator) -> (data: []byte, ok: bool) { dummy() }

    _begin_graphics_pass :: proc(id: base.Debug_ID, desc: Graphics_Pass_Desc) { dummy() }
    _end_graphics_pass :: proc() { dummy() }
    _begin_compute_pass :: proc(id: base.Debug_ID) { dummy() }
    _end_compute_pass :: proc() { dummy() }

    _set_graphics_pipeline :: proc(curr_pip: ^Graphics_Pipeline_State) { dummy() }
    _set_compute_pipeline :: proc(curr_pip: ^Compute_Pipeline_State) { dummy() }
    _set_bind_group :: proc(slot: int, bind_group: ^Bind_Group_State, constants_offsets: []u32) { dummy() }
    _set_vertex_buffer :: proc(slot: int, res: ^Resource_State, offset: int) { dummy() }
    _set_index_buffer :: proc(res: ^Resource_State, format: Index_Format, offset: int) { dummy() }

    _update_constants :: proc(res: ^Resource_State, data: []u8, offset: int) { dummy() }
    _update_buffer :: proc(res: ^Resource_State, offset: int, buffers: [][]u8) { dummy() }
    _update_texture :: proc(res: ^Resource_State, data: []byte, size, offset: [3]i32) { dummy() }

    _draw_non_indexed :: proc(vertex_num: int, instance_num: int, vertex_offset: int, instance_offset: int) { dummy() }
    _draw_indexed :: proc(index_num: int, instance_num: int, index_offset: int, vertex_offset: int, instance_offset: int) { dummy() }
    _dispatch_compute :: proc(size: [3]i32) { dummy() }

    _copy_texture :: proc(dst: ^Resource_State, src: ^Resource_State) -> bool { dummy() }
    _map_texture :: proc(res: ^Resource_State) -> (Mapped_Data, bool) { dummy() }
    _unmap_texture :: proc(res: ^Resource_State) -> bool { dummy() }

    _set_scissor :: proc(min: [2]i32, max: [2]i32) { dummy() }
}
