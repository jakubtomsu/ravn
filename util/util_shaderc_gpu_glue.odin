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

when gpu.BACKEND == gpu.BACKEND_D3D11 {
    SHADER_TARGET :: shaderc.Target.DXBC
    SHADER_BIN_EXT :: "dxbc"
} else when gpu.BACKEND == gpu.BACKEND_WGPU {
    SHADER_TARGET :: shaderc.Target.WGSL
    SHADER_BIN_EXT :: "wgsl"
} else {
    SHADER_TARGET :: shaderc.Target.Invalid
    SHADER_BIN_EXT :: "INVALID"
}

shader_kind_from_stage :: proc(stage: shaderc.Stage) -> gpu.Shader_Kind {
    switch stage {
    case .Invalid:   return .Invalid
    case .Vertex:   return .Vertex
    case .Pixel:    return .Pixel
    case .Compute:  return .Compute
    }
    assert(false)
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

        source, source_ok := vfs.read_file(fs, path)
        if !source_ok {
            log.errorf("Failed to read VFS file %q", path)
            return false
        }

        opts := shaderc.DEFAULT_OPTIONS
        opts.include_proc = shaderc_vfs_include_proc
        opts.user = cast(rawptr)&fs
        opts.stage = shaderc.get_path_stage(path)
        opts.target = SHADER_TARGET
        bin, bin_ok := shaderc.compile_from_source(path, string(source), opts)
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
        }
    }

    kind: gpu.Shader_Kind
    if strings.contains(path, ".vs.") {
        kind = .Vertex
    } else if strings.contains(path, ".ps.") {
        kind = .Pixel
    } else if strings.contains(path, ".cs.") {
        kind = .Compute
    }

    if !gpu.create_shader(handle, bin, kind = kind, name = name, loc = loc) {
        log.error("Failed to create GPU shader")
        return false
    }

    return true

}

shaderc_vfs_include_proc : shaderc.Include_Proc : proc(path: string, opts: shaderc.Options) -> (string, bool) {
    fs := cast(^vfs.VFS)opts.user
    for dir in opts.include_dirs {
        actual_path := fmt.tprintf("%s/%s", dir, path)
        data := vfs.read_file(fs^, actual_path) or_continue
        return string(data), true
    }
    return "", false
}
