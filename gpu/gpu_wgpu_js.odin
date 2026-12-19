#+vet explicit-allocators shadowing style unused
package ravn_gpu

import "vendor:wgpu"
import "core:log"

foreign import ravn_gpu_js "ravn_gpu"

foreign ravn_gpu_js {
    @(link_name = "get_adapter")
    _js_get_adapter :: proc "contextless" () -> wgpu.Adapter ---
    @(link_name = "get_device")
    _js_get_device  :: proc "contextless" () -> wgpu.Device ---
    @(link_name = "get_preferred_canvas_format")
    _js_get_preferred_canvas_format :: proc "contextless" () -> i32 ---
}

_wgpu_js_preferred_canvas_format :: proc() -> wgpu.TextureFormat {
    switch _js_get_preferred_canvas_format() {
    case 1: return .RGBA8Unorm
    case 2: return .BGRA8Unorm
    case:
        log.warn("Unknown preferred canvas format, falling back to RGBA8Unorm")
        return .RGBA8Unorm
    }
}

_wgpu_create_native_surface :: proc(instance: wgpu.Instance, window: rawptr, ptr: rawptr) -> wgpu.Surface {
    return wgpu.InstanceCreateSurface(
        instance,
        &wgpu.SurfaceDescriptor{
            nextInChain = &wgpu.SurfaceSourceCanvasHTMLSelector{
                sType = .SurfaceSourceCanvasHTMLSelector,
                selector = "#ravn-canvas",
            },
        },
    )
}
