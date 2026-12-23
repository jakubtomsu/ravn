package ravn_examples_all

import "core:fmt"

main :: proc() {
    fmt.println("This is just a stub package which imports everything in RAVN for easy 'odin check' and 'odin test'")
}

@(require) import "../base"
@(require) import "../platform"
@(require) import "../gpu"
@(require) import "../audio"
@(require) import "../audio/qoa"
@(require) import "../audio/wav"
@(require) import "../bvh"
@(require) import "../coll"
@(require) import "../geom"
@(require) import "../debugdraw"
@(require) import "../util"
@(require) import "../input"
@(require) import "../entities"
@(require) import "../shaderc"
@(require) import "../imgui"
@(require) import "../imgui/imgui_impl_gpu"
@(require) import "../imgui/imgui_impl_platform"
@(require) import "../imgui/imgui_util"
// @(require) import "../build"
@(require) import "../cheatsheet"
@(require) import "../web_export"

@(require) import audio_simple_example "audio_simple"
@(require) import debugdraw_example "debugdraw"
@(require) import imgui_example "imgui"
@(require) import triangle_example "triangle"
@(require) import hot_simple_example "hot_simple"
@(require) import triangle_gpu_sdl3_example "triangle_gpu_sdl3"
