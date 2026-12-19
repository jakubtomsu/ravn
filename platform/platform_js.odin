/*
NOTE: frame loop is done by the odin.js repeatedly calling `step`:

    @(private="file", export)
    step :: proc(dt: f32) -> bool {
        frame(dt)
        return true
    }

*/
#+build js
#+vet explicit-allocators shadowing unused
package ravn_platform

import "core:sys/wasm/js"
import "core:log"
import "core:unicode/utf8"

#assert(BACKEND == BACKEND_JS)

_CANVAS_ID :: "ravn-canvas"
_CANVAS_SELECTOR :: "#" + _CANVAS_ID

_State :: struct {
    hidden:         bool,
    focused:        bool,
    held_buttons:   bit_set[Button],
}

_Window :: struct { _: u8 }

@(rodata)
_cursor_icon_css := [Cursor_Icon]string {
    .Default      = "default",
    .Text_Input   = "text",
    .Wait         = "wait",
    .Crosshair    = "crosshair",
    .Progress     = "progress",
    .Move         = "move",
    .Not_Allowed  = "not-allowed",
    .Link_Pointer = "pointer",
    .Resize_NS    = "ns-resize",
    .Resize_EW    = "ew-resize",
    .Resize_NE_SW = "nesw-resize",
    .Resize_NW_SE = "nwse-resize",
}

/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// MARK: Common
//

_init :: proc() {
    for proc_ptr, kind in _js_event_callbacks {
        if proc_ptr == nil {
            continue
        }
        if !js.add_window_event_listener(kind, user_data = nil, callback = proc_ptr) {
            log.errorf("Failed to add '%v' event listener when initializing", kind)
        }
    }

    _init_js(_CANVAS_SELECTOR)
    _state.focused = bool(_js_is_focused())
    _state.hidden  = bool(_js_is_hidden())
}

_shutdown :: proc() {
    for proc_ptr, kind in _js_event_callbacks {
        if proc_ptr == nil {
            continue
        }
        if !js.remove_window_event_listener(kind, user_data = nil, callback = proc_ptr) {
            log.errorf("Failed to remove '%v' event listener when shutting down", kind)
        }
    }
}

_js_unimplemented :: proc(loc := #caller_location) {
    unimplemented(loc = loc)
}

_register_default_exception_handler :: proc() {

}

_release_held_buttons :: proc() {
    for b in Button {
        if b in _state.held_buttons {
            _event_queue_push(Event_Button{
                button  = b,
                pressed = false,
            })
        }
    }
    _state.held_buttons = {}
}

@(require_results)
_clipboard_set :: proc(data: string) -> bool {
    return bool(_js_clipboard_write(data))
}

@(require_results)
_clipboard_get :: proc(allocator := context.temp_allocator) -> (string, bool) {
    n := _js_last_paste_len()
    if n <= 0 {
        return "", false
    }
    buf := make([]u8, n, allocator)
    written := _js_last_paste_copy(raw_data(buf), i32(len(buf)))
    if written <= 0 {
        delete(buf, allocator)
        return "", false
    }
    return string(buf[:written]), true
}

@(require_results)
_get_gamepad_state :: proc(#any_int index: int) -> (result: Gamepad_State, ok: bool) {
    state: js.Gamepad_State
    if !js.get_gamepad_state(index, &state) {
        return {}, false
    }

    // https://w3c.github.io/gamepad/#remapping

    if state.buttons[12].pressed do result.buttons += {.DPad_Up}
    if state.buttons[13].pressed do result.buttons += {.DPad_Down}
    if state.buttons[14].pressed do result.buttons += {.DPad_Left}
    if state.buttons[15].pressed do result.buttons += {.DPad_Right}
    if state.buttons[9].pressed do result.buttons += {.Start}
    if state.buttons[8].pressed do result.buttons += {.Back}
    if state.buttons[10].pressed do result.buttons += {.Left_Thumb}
    if state.buttons[11].pressed do result.buttons += {.Right_Thumb}
    if state.buttons[4].pressed do result.buttons += {.Left_Shoulder}
    if state.buttons[5].pressed do result.buttons += {.Right_Shoulder}
    if state.buttons[0].pressed do result.buttons += {.A}
    if state.buttons[1].pressed do result.buttons += {.B}
    if state.buttons[2].pressed do result.buttons += {.X}
    if state.buttons[3].pressed do result.buttons += {.Y}

    result.axes = {
        .Left_Trigger = f32(state.buttons[6].value),
        .Right_Trigger = f32(state.buttons[7].value),
        .Left_Thumb_X = f32(state.axes[0]),
        .Left_Thumb_Y = -f32(state.axes[1]),
        .Right_Thumb_X = f32(state.axes[2]),
        .Right_Thumb_Y = -f32(state.axes[3]),
    }

    return result, true
}

@(require_results)
_set_gamepad_feedback :: proc(#any_int index: int, output: Gamepad_Feedback) -> bool {
    left  := clamp(output.left_motor_speed, 0, 1)
    right := clamp(output.right_motor_speed, 0, 1)
    return bool(_js_set_gamepad_rumble(i32(index), left, right, 100))
}

@(require_results)
_get_user_data_dir :: proc(allocator := context.allocator) -> string {
    return ""
}

_set_mouse_relative :: proc(window: Window, relative: bool) -> bool {
    // Browser only grants pointer lock inside a user gesture (handled in .Mouse_Down).
    // Releasing lock is allowed anywhere.
    if !relative && _get_pointer_lock(_CANVAS_SELECTOR) {
        _set_pointer_lock(_CANVAS_SELECTOR, false)
    }
    return true
}

_set_cursor_visible :: proc(visible: bool) {
    if visible {
        _js_set_cursor(_CANVAS_SELECTOR, _cursor_icon_css[_state.current_cursor_icon])
    } else {
        _js_set_cursor(_CANVAS_SELECTOR, "none")
    }
}

_set_cursor_icon :: proc(icon: Cursor_Icon) {
    if _state.mouse_visible {
        _js_set_cursor(_CANVAS_SELECTOR, _cursor_icon_css[icon])
    }
}

@(require_results)
_get_main_monitor_rect :: proc() -> Rect {
    return _get_window_rect({})
}

_open_url :: proc(url: string) {
    _js_open_url(url)
}


/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// MARK: Window
//

@(require_results)
_create_window :: proc(name: string, style: Window_Style = .Regular, full_rect: Rect = {}) -> Window {
    // no-op
    return {}
}

_destroy_window :: proc(window: Window) {
    // no-op
}

@(require_results)
_get_window_dpi_scale :: proc(window: Window) -> f32 {
    return f32(js.device_pixel_ratio())
}

_set_window_style :: proc(window: Window, style: Window_Style) {
    // no-op
}

_set_window_title :: proc(window: Window, name: string) {
    _js_set_document_title(name)
}


_set_window_pos :: proc(window: Window, pos: [2]i32) {
    // no-op
}

_set_window_size :: proc(window: Window, size: [2]i32) {
    // no-op
}

@(require_results)
_get_window_rect :: proc(window: Window) -> Rect {
    rect := js.get_bounding_client_rect(_CANVAS_ID)
    dpi := js.device_pixel_ratio()
    return {
        min = 0,
        size = {
            i32(f64(rect.width) * dpi),
            i32(f64(rect.height) * dpi),
        },
    }
}

_set_mouse_pos_window_relative :: proc(window: Window, pos: [2]i32) {
    // no-op
}

@(require_results)
_is_window_minimized :: proc(window: Window) -> bool {
    return _state.hidden
}

@(require_results)
_is_window_focused :: proc(window: Window) -> bool {
    return _state.focused
}

@(require_results)
_get_native_window_ptr :: proc(window: Window) -> rawptr {
    return rawptr(uintptr(1))
}

@(require_results)
_poll_window_events :: proc(window: Window) -> (ok: bool) {
    return false
}

@(require_results)
_file_dialog :: proc(mode: File_Dialog_Mode, default_path: string, patterns: []File_Pattern, title := "") -> (string, bool) {
    return {}, false
}


////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// MARK: Internal
//

_js_mouse_button :: proc(index: i16) -> Button {
    // https://developer.mozilla.org/en-US/docs/Web/API/MouseEvent/button
    switch index {
    case 0: return .Mouse_Left // Main button, usually the left button or the un-initialized state
    case 1: return .Mouse_Middle // Auxiliary button, usually the wheel button or the middle button (if present)
    case 2: return .Mouse_Right // Secondary button, usually the right button
    case 3: return .Mouse_Extra_1 // Fourth button, typically the Browser Back button
    case 4: return .Mouse_Extra_2 // Fifth button, typically the Browser Forward button
    }
    return .Invalid
}

_js_key_code_to_button :: proc(str: string) -> Button {
    // https://developer.mozilla.org/en-US/docs/Web/API/KeyboardEvent
    // https://developer.mozilla.org/en-US/docs/Web/API/KeyboardEvent/code
    // TODO: first match prefix for faster lookups?
    switch str {
    case "ArrowLeft":   return .Left
    case "ArrowRight":  return .Right
    case "ArrowUp":     return .Up
    case "ArrowDown":   return .Down

    case "Digit0": return .Num0
    case "Digit1": return .Num1
    case "Digit2": return .Num2
    case "Digit3": return .Num3
    case "Digit4": return .Num4
    case "Digit5": return .Num5
    case "Digit6": return .Num6
    case "Digit7": return .Num7
    case "Digit8": return .Num8
    case "Digit9": return .Num9

    case "KeyA": return .A
    case "KeyB": return .B
    case "KeyC": return .C
    case "KeyD": return .D
    case "KeyE": return .E
    case "KeyF": return .F
    case "KeyG": return .G
    case "KeyH": return .H
    case "KeyI": return .I
    case "KeyJ": return .J
    case "KeyK": return .K
    case "KeyL": return .L
    case "KeyM": return .M
    case "KeyN": return .N
    case "KeyO": return .O
    case "KeyP": return .P
    case "KeyQ": return .Q
    case "KeyR": return .R
    case "KeyS": return .S
    case "KeyT": return .T
    case "KeyU": return .U
    case "KeyV": return .V
    case "KeyW": return .W
    case "KeyX": return .X
    case "KeyY": return .Y
    case "KeyZ": return .Z

    case "Space":        return .Space
    case "Quote":        return .Apostrophe
    case "Comma":        return .Comma
    case "Minus":        return .Minus
    case "Period":       return .Period
    case "Slash":        return .Slash
    case "Semicolon":    return .Semicolon
    case "Equal":        return .Equal
    case "BracketLeft":  return .Left_Bracket
    case "Backslash":    return .Backslash
    case "BracketRight": return .Right_Bracket
    case "Backquote":    return .Backtick
    case "IntlBackslash": return .World_1
    case "IntlRo":       return .World_2

    case "Escape":       return .Escape
    case "Enter":        return .Enter
    case "Tab":          return .Tab
    case "Backspace":    return .Backspace
    case "Insert":       return .Insert
    case "Delete":       return .Delete
    case "PageUp":       return .Page_Up
    case "PageDown":     return .Page_Down
    case "Home":         return .Home
    case "End":          return .End
    case "CapsLock":     return .Capslock
    case "ScrollLock":   return .Scroll_Lock
    case "NumLock":      return .Num_Lock
    case "PrintScreen":  return .Print_Screen
    case "Pause":        return .Pause

    case "F1":  return .F1
    case "F2":  return .F2
    case "F3":  return .F3
    case "F4":  return .F4
    case "F5":  return .F5
    case "F6":  return .F6
    case "F7":  return .F7
    case "F8":  return .F8
    case "F9":  return .F9
    case "F10": return .F10
    case "F11": return .F11
    case "F12": return .F12
    case "F13": return .F13
    case "F14": return .F14
    case "F15": return .F15
    case "F16": return .F16
    case "F17": return .F17
    case "F18": return .F18
    case "F19": return .F19
    case "F20": return .F20
    case "F21": return .F21
    case "F22": return .F22
    case "F23": return .F23
    case "F24": return .F24

    case "Numpad0":        return .Keypad_0
    case "Numpad1":        return .Keypad_1
    case "Numpad2":        return .Keypad_2
    case "Numpad3":        return .Keypad_3
    case "Numpad4":        return .Keypad_4
    case "Numpad5":        return .Keypad_5
    case "Numpad6":        return .Keypad_6
    case "Numpad7":        return .Keypad_7
    case "Numpad8":        return .Keypad_8
    case "Numpad9":        return .Keypad_9
    case "NumpadDecimal":  return .Keypad_Decimal
    case "NumpadDivide":   return .Keypad_Divide
    case "NumpadMultiply": return .Keypad_Multiply
    case "NumpadSubtract": return .Keypad_Subtract
    case "NumpadAdd":      return .Keypad_Add
    case "NumpadEnter":    return .Keypad_Enter
    case "NumpadEqual":    return .Keypad_Equal

    case "ShiftLeft":    return .Left_Shift
    case "ControlLeft":  return .Left_Control
    case "AltLeft":      return .Left_Alt
    case "MetaLeft":     return .Left_Super
    case "ShiftRight":   return .Right_Shift
    case "ControlRight": return .Right_Control
    case "AltRight":     return .Right_Alt
    case "MetaRight":    return .Right_Super
    case "ContextMenu":  return .Menu
    }

    return .Invalid
}


_JS_Event_Callback :: #type proc(event: js.Event)

@(rodata)
_js_event_callbacks := [js.Event_Kind]_JS_Event_Callback {
    .Invalid = nil,
    .Load = nil,
    .Unload = nil,
    .Error = nil,

    .Resize = proc(e: js.Event) {
        _event_queue_push(Event_Window_Size{
            size = _get_window_rect({}).size,
        })
    },

    .Visibility_Change = proc(e: js.Event) {
        hidden := bool(_js_is_hidden())
        _state.hidden = hidden
        if hidden {
            _release_held_buttons()
        }
    },

    .Focus = proc(e: js.Event) {
        _state.focused = true
    },

    .Blur = proc(e: js.Event) {
        _state.focused = false
        _release_held_buttons()
    },

    .Fullscreen_Change = nil,
    .Fullscreen_Error = nil,
    .Click = nil,
    .Double_Click = nil,

    .Mouse_Move = proc(e: js.Event) {
        assert(e.kind == .Mouse_Move)

        // If the app wants the mouse locked, and it's not locked
        // because the browser decided so (e.g. user pressed Escape),
        // don't return mouse movement.
        if _state.mouse_relative && !_get_pointer_lock(_CANVAS_SELECTOR) {
            return
        }

        rect := js.get_bounding_client_rect(_CANVAS_ID)
        dpi := js.device_pixel_ratio()

        _event_queue_push(Event_Mouse{
            pos = {
                i32((f64(e.mouse.client.x) - f64(rect.x)) * dpi),
                i32((f64(e.mouse.client.y) - f64(rect.y)) * dpi),
            },
            move = {
                i32(f64(e.mouse.movement.x) * dpi),
                i32(f64(e.mouse.movement.y) * dpi),
            },
        })
    },

    .Mouse_Over = nil,
    .Mouse_Out = nil,

    .Mouse_Up = proc(e: js.Event) {
        assert(e.kind == .Mouse_Up)
        button := _js_mouse_button(e.mouse.button)
        if button == .Invalid {
            return
        }
        _state.held_buttons -= {button}
        _event_queue_push(Event_Button{
            button = button,
            pressed = false,
        })
    },

    .Mouse_Down = proc(e: js.Event) {
        assert(e.kind == .Mouse_Down)

        button := _js_mouse_button(e.mouse.button)
        if button == .Invalid {
            return
        }
        _state.held_buttons += {button}

        _event_queue_push(Event_Button{
            button = button,
            pressed = true,
        })

        if _state.mouse_relative && !_get_pointer_lock(_CANVAS_SELECTOR) {
            _set_pointer_lock(_CANVAS_SELECTOR, true)
        }
    },

    .Key_Up = proc(e: js.Event) {
        assert(e.kind == .Key_Up)
        button := _js_key_code_to_button(e.key.code)
        if button == .Invalid {
            return
        }
        _state.held_buttons -= {button}
        _event_queue_push(Event_Button{
            button  = button,
            pressed = false,
        })
    },

    .Key_Down = proc(e: js.Event) {
        assert(e.kind == .Key_Down)
        button := _js_key_code_to_button(e.key.code)
        if button != .Invalid {
            _state.held_buttons += {button}
            _event_queue_push(Event_Button{
                button  = button,
                pressed = true,
            })
        }

        if !e.key.ctrl && !e.key.meta {
            r, size := utf8.decode_rune_in_string(e.key.key)
            if size == len(e.key.key) && r >= 0x20 && r != 0x7f && r != utf8.RUNE_ERROR {
                _event_queue_push(Event_Char{char = r})
            }
        }
    },

    .Key_Press = nil, // obsolete

    .Scroll = proc(e: js.Event) {
        assert(e.kind == .Scroll)
        event: Event_Scroll
        event.delta = {f32(e.scroll.delta.x), -f32(e.scroll.delta.y)}
        _event_queue_push(event)
    },

    .Wheel = proc(e: js.Event) {
        assert(e.kind == .Wheel)
        scale: f64 = 1.0
        switch int(e.wheel.delta_mode) {
        case 0: scale = 1.0 // pixel
        case 1: scale = 16.0 // line
        case 2: scale = f64(js.get_bounding_client_rect(_CANVAS_ID).height) // page
        }
        _event_queue_push(Event_Scroll{
            delta = {
                f32(f64(e.wheel.delta.x) * scale),
                -f32(f64(e.wheel.delta.y) * scale),
            },
        })
    },

    .Focus_In = nil,
    .Focus_Out = nil,

    .Submit = nil,
    .Change = nil,
    .Hash_Change = nil,
    .Select = nil,

    .Animation_Start = nil,
    .Animation_End = nil,
    .Animation_Iteration = nil,
    .Animation_Cancel = nil,

    .Copy = nil,
    .Cut = nil,
    .Paste = nil,

    .Pointer_Cancel = nil,
    .Pointer_Down = nil,
    .Pointer_Enter = nil,
    .Pointer_Leave = nil,
    .Pointer_Move = nil,
    .Pointer_Over = nil,
    .Pointer_Up = nil,
    .Got_Pointer_Capture = nil,
    .Lost_Pointer_Capture = nil,
    .Pointer_Lock_Change = nil,
    .Pointer_Lock_Error = nil,

    .Selection_Change = nil,
    .Selection_Start = nil,

    .Touch_Cancel = nil,
    .Touch_End = nil,
    .Touch_Move = nil,
    .Touch_Start = nil,
    .Transition_Start = nil,
    .Transition_End = nil,
    .Transition_Run = nil,
    .Transition_Cancel = nil,
    .Context_Menu = nil,

    .Gamepad_Connected = nil,
    .Gamepad_Disconnected = nil,

    .Custom = nil,
}


foreign import "odin_env"

foreign odin_env {
    @(link_name="time_now")     _time_now :: proc "contextless" () -> i64 ---
    @(link_name="tick_now")     _tick_now :: proc "contextless" () -> f64 ---
}


@(export)
foreign import ravn_platform_js "ravn_platform"

foreign ravn_platform_js {
    @(link_name="init")
    _init_js :: proc "contextless" (canvas: string) ---

    @(link_name="set_pointer_lock")
    _set_pointer_lock :: proc "contextless" (canvas: string, lock: b32) ---

    @(link_name="get_pointer_lock")
    _get_pointer_lock :: proc "contextless" (canvas: string) -> b32 ---

    @(link_name="set_document_title")
    _js_set_document_title :: proc "contextless" (title: string) ---

    @(link_name="set_cursor")
    _js_set_cursor :: proc "contextless" (canvas: string, css_cursor: string) ---

    @(link_name="open_url")
    _js_open_url :: proc "contextless" (url: string) ---

    @(link_name="is_focused")
    _js_is_focused :: proc "contextless" () -> b32 ---

    @(link_name="is_hidden")
    _js_is_hidden :: proc "contextless" () -> b32 ---

    @(link_name="clipboard_write")
    _js_clipboard_write :: proc "contextless" (data: string) -> b32 ---

    @(link_name="last_paste_len")
    _js_last_paste_len :: proc "contextless" () -> i32 ---

    @(link_name="last_paste_copy")
    _js_last_paste_copy :: proc "contextless" (dst: [^]u8, cap: i32) -> i32 ---

    @(link_name="set_gamepad_rumble")
    _js_set_gamepad_rumble :: proc "contextless" (index: i32, left: f32, right: f32, duration_ms: f32) -> b32 ---
}