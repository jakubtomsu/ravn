package ravn_util

import "core:strings"
import "core:fmt"
import "core:os"
import "core:log"
import "../base"
import "../gpu"
import "../shaderc"
import "../vfs"

// Default to precompiled shaders in release builds. Otherwise compile from source.
SHADERC_ENABLED :: #config(SHADERC_ENABLED, !base.RELEASE) && ODIN_OS != .JS

when gpu.BACKEND == .D3D11 {
    SHADER_TARGET :: shaderc.Target.DXBC
    SHADER_BIN_EXT :: "dxbc"
} else when gpu.BACKEND == .WGPU {
    SHADER_TARGET :: shaderc.Target.WGSL
    SHADER_BIN_EXT :: "wgsl"
} else {
    SHADER_TARGET :: shaderc.Target.Invalid
    SHADER_BIN_EXT :: "INVALID"
}

shader_kind_from_stage :: proc(stage: shaderc.Stage) -> gpu.Shader_Kind {
    switch stage {
    case .Invalid:      return .Invalid
    case .Vertex:       return .Vertex
    case .Pixel:        return .Pixel
    case .Compute:      return .Compute
    }
    assert(false)
    return .Invalid
}

shader_kind_from_path :: proc(path: string) -> gpu.Shader_Kind {
    if strings.contains(path, ".vs.") {
        return .Vertex
    } else if strings.contains(path, ".ps.") {
        return .Pixel
    } else if strings.contains(path, ".cs.") {
        return .Compute
    }
    return .Invalid
}

load_shader :: proc(
    handle: ^gpu.Shader_Handle,
    fs:     vfs.VFS,
    path:   string,
    name    := #caller_expression(handle),
    loc     := #caller_location,
) -> bool {
    fs := fs

    when SHADERC_ENABLED {
        if shaderc._state == nil {
            if !shaderc.init() {
                log.error("Failed to init shaderc")
                return false
            }
        }

        opts := shaderc.Options{
            include_proc = shaderc.vfs_include_proc,
            include_data = cast(rawptr)&fs,
            target = SHADER_TARGET,
        }
        bin, bin_ok := shaderc.compile(fs, path, opts)
        if !bin_ok {
            log.errorf("Failed to compile shader %q", path)
            return false
        }

    } else {
        bin_path := fmt.tprintf("%s.%s", path, SHADER_BIN_EXT)
        bin, bin_ok := vfs.read_file(fs, bin_path)
        if !bin_ok {
            log.errorf("Failed to read VFS file %q", bin_path)
            return false
        }``
    }

    if !gpu.create_shader(handle, bin, kind = shader_kind_from_path(path), name = name, loc = loc) {
        log.error("Failed to create GPU shader")
        return false
    }

    return true

}
