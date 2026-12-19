package ravn_imgui_example

import "base:runtime"
import "core:log"
import "core:time"
import "core:debug/trace"
import "../../gpu"
import "../../platform"
import "../../imgui"
import "../../imgui/imgui_impl_platform"
import "../../imgui/imgui_util"

// Only required for test infrastructure in ravn repo. Ignore in your own code.
EXPORT :: #config(EXPORT, true)

state: State

State :: struct {
    window: platform.Window,
    ctx:    runtime.Context,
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
    state.ctx = context

    platform.init()
    state.window = platform.create_window("RAVN Triangle Example")
    gpu.init(window = platform.get_native_window_ptr(state.window))
    imgui_util.init(state.window)
}

shutdown :: proc() {
    imgui_util.shutdown()
    gpu.shutdown()
    platform.shutdown()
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

    for event in platform.poll_window_events(state.window) {
        imgui_impl_platform.process_event(event)
        #partial switch ev in event {
        case platform.Event_Exit:
            return false
        case platform.Event_Button:
            if ev.button == .Escape {
                return false
            }
        }
    }

    imgui_util.new_frame()

    imgui.ShowDemoWindow()

    gpu.resize_swapchain(platform.get_native_window_ptr(state.window), platform.get_window_rect(state.window).size)

    gpu.begin_frame()
    defer gpu.end_frame()

    imgui_util.render_pass(clear_mode = .Clear)

    return true
}