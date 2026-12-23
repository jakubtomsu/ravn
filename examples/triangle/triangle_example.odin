package ravn_triangle_example

import "base:runtime"
import "core:log"
import "core:debug/trace"
import "core:slice"
import "core:time"
import "../../util"
import "../../gpu"
import "../../platform"
import "../../shaderc"
import "../../vfs"

// Only required for test infrastructure in ravn repo. Ignore in your own code.
EXPORT :: #config(EXPORT, true)

state: ^State

State :: struct {
    window: platform.Window,
    ctx:    runtime.Context,
    pip:    gpu.Graphics_Pipeline_Handle,
    vbuf:   gpu.Resource_Handle,
}

Vertex :: struct {
    pos:    [3]f32,
    col:    [4]f32,
}

Constants :: struct {
    col:    [4]f32,
}

main :: proc() {
    if ODIN_OS != .JS {
        prev_tick := time.tick_now()
        for {
            curr_tick := time.tick_now()
            step(time.duration_seconds(time.tick_diff(prev_tick, curr_tick))) or_break
            prev_tick = curr_tick
        }
    }
}

init :: proc() {
    context.logger = log.create_console_logger()
    context.assertion_failure_proc = trace.assertion_failure_proc
    
    state = new(State)
    state.ctx = context

    platform.init()
    state.window = platform.create_window("RAVN Triangle Example")
    gpu.init(window = platform.get_native_window_ptr(state.window))

    fs := vfs.make(context.temp_allocator)
    vfs.add_const_dir(&fs, #load_directory("."))
    for k, v in fs.files {
        log.info(k, len(v))
    }

    ps: gpu.Shader_Handle; util.load_shader(&ps, fs, "triangle.ps.slang") or_else panic("shader")
    vs: gpu.Shader_Handle; util.load_shader(&vs, fs, "triangle.vs.slang") or_else panic("shader")

    gpu.create_graphics_pipeline(&state.pip, gpu.make_graphics_pipeline_desc(
        vs = vs,
        ps = ps,
        vertex_layouts = { gpu.make_vertex_layout(Vertex, .Vertex) },
        color_formats = { .Swapchain },
    )) or_else panic("pip")

    gpu.create_buffer(&state.vbuf, .Vertex, size_of(Vertex), data = slice.to_bytes([]Vertex{
        {{ 0.5, -0.5, 0}, {1, 0, 0, 1}},
        {{   0,  0.5, 0}, {0, 1, 0, 1}},
        {{-0.5, -0.5, 0}, {0, 0, 1, 1}},
    })) or_else panic("vbuf")
}

shutdown :: proc() {
    gpu.shutdown()
    platform.shutdown()
}

@(export = EXPORT)
hotreload :: proc "contextless" (data: ^State) -> (result: ^State) {
    result = state
    state = data
    return result
}

@(export = EXPORT)
step :: proc(delta64: f64) -> (keep_going: bool) {
    if state.ctx == {} {
        init()
    }

    context = state.ctx
    defer free_all(context.temp_allocator)

    defer if !keep_going {
        shutdown()
    }

    delta := f32(delta64)
    for event in platform.poll_window_events(state.window) {
        #partial switch ev in event {
        case platform.Event_Exit:
            return false
        case platform.Event_Button:
            if ev.button == .Escape {
                return false
            }
        }
    }

    gpu.resize_swapchain(platform.get_native_window_ptr(state.window), platform.get_window_rect(state.window).size)

    gpu.begin_frame()

    if gpu.scope_graphics_pass("main", {
        colors = { 0 = { resource = gpu.SWAPCHAIN_HANDLE, clear_mode = .Clear, clear_val = {0.05, 0.05, 0.2, 1} }},
    }) {
        gpu.set_graphics_pipeline(state.pip)
        gpu.set_vertex_buffer(0, state.vbuf)
        gpu.draw_non_indexed(3)
    }

    gpu.end_frame(true)

    return true
}
