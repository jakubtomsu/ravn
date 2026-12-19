#+build wasm32, wasm64p32
package imgui

@(require) import _ "vendor:libc-shim"

// Handle static destructors emitted by clang
@(export, link_name = "__cxa_atexit")
__cxa_atexit :: proc "c" (func: rawptr, arg: rawptr, dso_handle: rawptr) -> i32 {
	return 0
}
