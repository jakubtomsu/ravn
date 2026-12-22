#+vet explicit-allocators shadowing style
package ravn_shaderc

when ODIN_OS == .Windows {
    DEFAULT_TARGET :: Target.DXBC
} else {
    DEFAULT_TARGET :: Target.WGSL
}

Target :: enum u8 {
    Invalid = 0,
    DXBC,
    HLSL,
    WGSL,
    SPIRV,
}

Stage :: enum u8 {
    Invalid = 0,
    Vertex,
    Pixel,
    Compute,
}

Options :: struct {
    target:         Target,
    stage:          Stage,
    defines:        [][2]string,
    release:        bool,
    include_proc:   Include_Proc,
    include_data:   rawptr,
    include_dirs:   [dynamic; 32]string,
    user:           rawptr,
}

Include_Proc :: #type proc (path: string, opts: Options) -> (string, bool)
