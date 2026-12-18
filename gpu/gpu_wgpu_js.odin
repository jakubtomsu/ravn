#+vet explicit-allocators shadowing style unused
package ravn_gpu

import "vendor:wgpu"

foreign import ravn_gpu_js "ravn_gpu"

foreign ravn_gpu_js {
    @(link_name = "get_adapter")
    _js_get_adapter :: proc "contextless" () -> wgpu.Adapter ---
    @(link_name = "get_device")
    _js_get_device  :: proc "contextless" () -> wgpu.Device ---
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
