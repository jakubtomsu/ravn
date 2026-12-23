package ravn_debugdraw_example

import "base:runtime"
import "core:log"
import "core:math"
import "core:math/linalg"
import "core:debug/trace"
import "core:time"
import "../../debugdraw"
import "../../gpu"
import "../../platform"
import "../../input"
import "../../util"

// Only required for test infrastructure in ravn repo. Ignore in your own code.
EXPORT :: #config(EXPORT, true)

state: ^State

State :: struct {
    ctx:        runtime.Context,
    window:     platform.Window,
    depthbuf:   gpu.Resource_Handle,
    time:       f32,
}

main :: proc() {
    if ODIN_BUILD_MODE == .Executable && ODIN_OS != .JS {
        prev_tick := time.tick_now()
        for {
            curr_tick := time.tick_now()
            step(time.duration_seconds(time.tick_diff(prev_tick, curr_tick))) or_break
            prev_tick = curr_tick
        }
    }
}

shutdown :: proc() {
    input.shutdown()
    debugdraw.shutdown()
    gpu.shutdown()
    platform.shutdown()
}

init :: proc() {
    context.logger = log.create_console_logger()
    context.assertion_failure_proc = trace.assertion_failure_proc

    platform.init()
    state.window = platform.create_window("RAVN Example")
    gpu.init(window = platform.get_native_window_ptr(state.window))
    input.init()

    gpu.create_texture_2d(&state.depthbuf,
        gpu.make_texture_desc(.Depth_F32, {**platform.get_window_rect(state.window).size, 1}, flags = {.Render_Texture}),
    ) or_else panic("depthbuf")

    debugdraw.init(
        target_color = gpu.SWAPCHAIN_HANDLE,
        target_depth = state.depthbuf,
        depth_write = true,
        depth_comparison = .Less_Equal,
    )

    state.ctx = context
}

@(export = EXPORT)
hotreload :: proc "contextless" (new: ^State) -> (old: ^State, h: u64) {
    h = util.hash_type(State)
    old = state
    state = new
    return
}

@(export = EXPORT)
step :: proc(delta64: f64) -> (keep_going: bool) {
    if state == nil {
        state = new(State)
        init()
    }

    context = state.ctx
    defer free_all(context.temp_allocator)

    defer if !keep_going {
        shutdown()
    }

    delta := f32(delta64)
    state.time += delta

    input.update(delta)
    for event in platform.poll_window_events(state.window) {
        input.apply_event(event)
        #partial switch ev in event {
        case platform.Event_Exit:
            return false
        }
    }

    if input.button_pressed(.Escape) {
        return false
    }

    if input.button_pressed(.Space) {
        debugdraw.sphere(0, 1, time = 1) // persistent
    }

    // Debugdraw demo
    {
        debugdraw.grid({0, -0.01, 0}, {2, 0, 0}, {0, 0, 2}, col = {debugdraw.LIGHT_GRAY/2, debugdraw.GRAY/2})
        // debugdraw.basis(0, 1)

        debugdraw.tri(
            {1, 0, 1} + {-1, 0, -1} * 0.6,
            {1, 0, 1} + { 0, 0,  1} * 0.6,
            {1, 0, 1} + { 1, 0,  0} * 0.6,
        )

        debugdraw.tri(
            {1, 0, 1} + {-1, 0, -1} * 0.5,
            {1, 0, 1} + { 0, 0,  1} * 0.5,
            {1, 0, 1} + { 1, 0,  0} * 0.5,
            col = debugdraw.LIGHT_BLUE,
            fill = true,
        )

        debugdraw.arrow(0, 1, 0.1)
        debugdraw.arrow(0, {0, 1, 0}, 0.1, debugdraw.RED)

        debugdraw.circle({-1, 0, 1}, 0.6)
        debugdraw.circle({-1, 0, 1}, 0.5, col = debugdraw.LIGHT_GREEN, fill = true)

        debugdraw.box({-1, 0, -1}, 0.6)
        debugdraw.box({-1, 0, -1}, 0.5, col = debugdraw.ORANGE, fill = true)

        debugdraw.sphere({1, 0, -1}, 0.6)
        debugdraw.sphere({1, 0, -1}, 0.5, col = debugdraw.ORANGE, fill = true)

        debugdraw.hemisphere({3, 0, -1}, 0.6)
        debugdraw.hemisphere({3, 0, -1}, 0.5, col = debugdraw.RED, fill = true)

        debugdraw.cylinder({1, 0, -3}, 0.6)
        debugdraw.cylinder({1, 0, -3}, 0.5, col = debugdraw.YELLOW, fill = true)

        debugdraw.cone({-3, 0, 1}, 0.6)
        debugdraw.cone({-3, 0, 1}, 0.5, col = debugdraw.PURPLE, fill = true)

        debugdraw.hemisphere({3, 0, -1}, 0.6)
        debugdraw.hemisphere({3, 0, -1}, 0.5, col = debugdraw.GREEN, fill = true)
    }

    window_size := platform.get_window_rect(state.window).size
    gpu.resize_swapchain(platform.get_native_window_ptr(state.window), window_size)
    gpu.resize_texture(&state.depthbuf, {**window_size, 1})


    gpu.begin_frame()
    defer gpu.end_frame(true)

    cam_proj :=
        linalg.matrix4_perspective_f32(math.PI * 0.4, f32(window_size.x) / f32(window_size.y), 0.01, 1000.0) *
        linalg.matrix4_translate_f32({0, 0, -5}) *
        linalg.matrix4_rotate_f32(0.5, {1, 0, 0}) *
        linalg.matrix4_rotate_f32(state.time * 0.5, {0, 1, 0})

    debugdraw.render_pass(cam_proj, delta, .Clear, 0, .Clear, 1)

    return true
}
