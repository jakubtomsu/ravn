package main

import "core:debug/trace"
import "core:flags"
import "core:fmt"
import "core:log"
import "core:os"
import "core:strings"

DEAR_BINDINGS_BASE :: "https://github.com/dearimgui/dear_bindings/releases/download/DearBindings_v0.24_ImGui_v1.92.9b-docking"
IMGUI_TAG :: "v1.92.9b-docking"

DEAR_BINDINGS_FILES :: [?]string{
    "dcimgui.cpp",
    "dcimgui.h",
    "dcimgui_internal.cpp",
    "dcimgui_internal.h",
}

SOURCES :: [3]string{
    "imgui_unity_build.cpp",
    "dear_bindings/dcimgui.cpp",
    "dear_bindings/dcimgui_internal.cpp",
}

// Run from ravn/imgui as:
//   odin run build                    (clone if missing, build native + wasm)
//   odin run build -- -clone -wasm    (CI / web only)
//   odin run build -- -native -debug  (native debug build)
// Or from ravn/ as:
//   odin run imgui/build -- -clone -wasm -dir:imgui
main :: proc() {
    context.assertion_failure_proc = trace.assertion_failure_proc
    context.logger = log.create_console_logger()

    Args :: struct {
        clone:  bool   `usage:"Download dear_bindings and shallow-clone ImGui"`,
        native: bool   `usage:"Build native static library for current ODIN_OS / ODIN_ARCH"`,
        wasm:   bool   `usage:"Build imgui_js_wasm32.o for js_wasm32"`,
        debug:  bool   `usage:"Build native library with debug info"`,
        force:  bool   `usage:"Re-download dear_bindings and re-clone ImGui even if present"`,
        dir:    string `usage:"Path to the imgui package directory (defaults to current directory)"`,
    }

    args: Args
    flags.parse_or_exit(&args, os.args)

    if !args.clone && !args.native && !args.wasm {
        args.clone = true
        args.native = true
        args.wasm = true
    }

    dir := strings.trim_right(args.dir, "/\\")
    if dir == "" {
        dir = "."
    }

    if args.clone {
        clone_sources(dir, args.force)
    }
    if args.native {
        build_native(dir, args.debug)
    }
    if args.wasm {
        build_wasm(dir)
    }
}

clone_sources :: proc(dir: string, force: bool) {
    bindings_dir := path_in(dir, "dear_bindings")
    if err := os.make_directory_all(bindings_dir); err != nil {
        log.errorf("Failed to create %s: %v", bindings_dir, err)
        os.exit(1)
    }

    for file in DEAR_BINDINGS_FILES {
        rel_dst := fmt.tprintf("dear_bindings/%s", file)
        full_dst := path_in(dir, rel_dst)
        if !force && os.exists(full_dst) {
            log.infof("%s already exists, skipping.", rel_dst)
            continue
        }
        url := fmt.tprintf("%s/%s", DEAR_BINDINGS_BASE, file)
        log.infof("Downloading %s...", file)
        run(dir, {"curl", "-fSL", url, "-o", rel_dst})
    }

    imgui_dir := path_in(dir, "imgui")
    if os.exists(imgui_dir) {
        if !force {
            log.info("imgui/ already exists, skipping clone.")
            return
        }
        log.info("Removing existing imgui/...")
        if err := os.remove_all(imgui_dir); err != nil {
            log.errorf("Failed to remove %s: %v", imgui_dir, err)
            os.exit(1)
        }
    }

    log.infof("Cloning imgui (%s)...", IMGUI_TAG)
    run(dir, {
        "git", "clone",
        "--branch", IMGUI_TAG,
        "--depth", "1",
        "https://github.com/ocornut/imgui.git",
        "imgui",
    })
}

native_lib_name :: proc() -> string {
    when ODIN_OS == .Windows {
        when ODIN_ARCH == .amd64 {
            return "imgui_windows_x86_64.lib"
        } else when ODIN_ARCH == .arm64 {
            return "imgui_windows_arm64.lib"
        } else {
            #panic("ImGui is not supported on this Windows architecture")
        }
    } else when ODIN_OS == .Linux {
        when ODIN_ARCH == .amd64 {
            return "libimgui_linux_x86_64.a"
        } else when ODIN_ARCH == .arm64 {
            return "libimgui_linux_arm64.a"
        } else {
            #panic("ImGui is not supported on this Linux architecture")
        }
    } else when ODIN_OS == .Darwin {
        when ODIN_ARCH == .amd64 {
            return "libimgui_macosx_x86_64.a"
        } else when ODIN_ARCH == .arm64 {
            return "libimgui_macosx_arm64.a"
        } else {
            #panic("ImGui is not supported on this macOS architecture")
        }
    } else {
        #panic("ImGui is not supported on this OS")
    }
}

build_native :: proc(dir: string, debug: bool) {
    out_lib := native_lib_name()
    log.infof("Building native lib (%s)...", out_lib)

    obj_ext := ".obj" when ODIN_OS == .Windows else ".o"
    objs: [len(SOURCES)]string

    for src, i in SOURCES {
        stem := strings.trim_suffix(src[strings.last_index_byte(src, '/')+1:], ".cpp")
        obj := fmt.tprintf("%s.native%s", stem, obj_ext)
        objs[i] = obj

        cmd := make([dynamic]string, context.temp_allocator)
        append(&cmd, "clang++", "-c")
        if debug {
            append(&cmd, "-O0", "-g")
        } else {
            append(&cmd, "-O2")
        }
        when ODIN_OS == .Windows {
            append(&cmd, "-fms-runtime-lib=static_debug" if debug else "-fms-runtime-lib=static")
        } else {
            append(&cmd, "-fPIC")
        }
        append(&cmd, "-Iimgui", "-DIMGUI_DISABLE_OBSOLETE_FUNCTIONS", src, "-o", obj)
        run(dir, cmd[:])
    }

    remove_if_exists(path_in(dir, out_lib))

    arch_cmd := make([dynamic]string, context.temp_allocator)
    when ODIN_OS == .Windows {
        append(&arch_cmd, "llvm-ar", "rcs", out_lib)
    } else {
        append(&arch_cmd, "ar", "rcs", out_lib)
    }
    for obj in objs {
        append(&arch_cmd, obj)
    }
    run(dir, arch_cmd[:])

    for obj in objs {
        remove_if_exists(path_in(dir, obj))
    }
    log.infof("Built %s successfully.", out_lib)
}

build_wasm :: proc(dir: string) {
    log.info("Building WASM lib (imgui_js_wasm32.o)...")

    odin_root := strings.trim_right(ODIN_ROOT, "/\\")
    libc_shim_inc := fmt.tprintf("%s/vendor/libc-shim/include", odin_root)
    if !os.exists(fmt.tprintf("%s/stdio.h", libc_shim_inc)) {
        log.errorf("Could not find vendor/libc-shim/include at %s", libc_shim_inc)
        os.exit(1)
    }

    wasm_ld := find_wasm_ld(odin_root)
    objs: [len(SOURCES)]string

    for src, i in SOURCES {
        stem := strings.trim_suffix(src[strings.last_index_byte(src, '/')+1:], ".cpp")
        obj := fmt.tprintf("%s.wasm.o", stem)
        objs[i] = obj

        cmd := []string{
            "clang++",
            "--target=wasm32",
            "-O2",
            "-ffreestanding",
            "-nostdlibinc",
            "-fno-exceptions",
            "-fno-rtti",
            "-fno-threadsafe-statics",
            "-isystem", libc_shim_inc,
            "-Iimgui",
            "-DIMGUI_DISABLE_OBSOLETE_FUNCTIONS",
            "-DIMGUI_DISABLE_FILE_FUNCTIONS",
            "-DIMGUI_DISABLE_DEFAULT_SHELL_FUNCTIONS",
            "-DIMGUI_DISABLE_DEFAULT_ALLOCATORS",
            "-include", "imgui_wasm_shim.h",
            "-c", src,
            "-o", obj,
        }
        run(dir, cmd)
    }

    out_obj :: "imgui_js_wasm32.o"
    remove_if_exists(path_in(dir, out_obj))

    link_cmd := make([dynamic]string, context.temp_allocator)
    append(&link_cmd, wasm_ld, "-r")
    for obj in objs {
        append(&link_cmd, obj)
    }
    append(&link_cmd, "-o", out_obj)
    run(dir, link_cmd[:])

    for obj in objs {
        remove_if_exists(path_in(dir, obj))
    }
    log.infof("Built %s successfully.", out_obj)
}

find_wasm_ld :: proc(odin_root: string) -> string {
    when ODIN_OS == .Windows {
        bundled := fmt.tprintf("%s/bin/wasm-ld.exe", odin_root)
    } else {
        bundled := fmt.tprintf("%s/bin/wasm-ld", odin_root)
    }
    if os.exists(bundled) {
        return bundled
    }
    return "wasm-ld"
}

path_in :: proc(dir, rel: string) -> string {
    if dir == "." || dir == "" {
        return rel
    }
    return fmt.tprintf("%s/%s", dir, rel)
}

remove_if_exists :: proc(path: string) {
    if os.exists(path) {
        _ = os.remove(path)
    }
}

run :: proc(dir: string, cmd: []string) {
    desc := os.Process_Desc{
        command = cmd,
    }
    if dir != "." && dir != "" {
        desc.working_dir = dir
    }

    state, stdout, stderr, err := os.process_exec(desc, context.temp_allocator)
    if len(stdout) > 0 do fmt.print(string(stdout))
    if len(stderr) > 0 do fmt.eprint(string(stderr))
    if err != nil {
        log.errorf("Failed to run %s: %v", cmd[0], err)
        os.exit(1)
    }
    if state.exit_code != 0 {
        log.errorf("%s exited with code %d", cmd[0], state.exit_code)
        os.exit(1)
    }
}
