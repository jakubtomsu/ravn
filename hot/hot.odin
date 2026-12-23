package ravn_hot

import "core:os"
import "core:log"
import "core:fmt"
import "core:time"
import "core:strings"
import "core:strconv"
import "core:dynlib"

ODIN_EXE :: "odin"

when ODIN_OS == .Windows {
    DLL_EXT :: ".dll"
} else when ODIN_OS == .Darwin {
    DLL_EXT :: ".dylib"
} else {
    DLL_EXT :: ".so"
}

Patch_Pointer_ID :: enum {
    _ravn_audio_state,
    _ravn_coll_state,
    _ravn_debugdraw_state,
    _ravn_gpu_state,
    _ravn_input_state,
    _ravn_platform_state,
    _ravn_shaderc_state,
}

Module :: struct #all_or_none {
    lib:            dynlib.Library,
    step:           proc "contextless" (f64) -> bool,
    hotreload:      proc "contextless" (rawptr) -> (rawptr, u64),
    patch_ptrs:     [Patch_Pointer_ID]^rawptr,
}

File :: struct {
    path: string,
    version: int,
}

compile :: proc(pkg, pkg_name: string, version: int) -> bool {
    path := fmt.tprintf("%s%i%s", pkg_name, version, DLL_EXT)
    if os.is_file(path) {
        log.errorf("Hot reload output already exists: %s", path)
        return false
    }

    state, stdout, stderr, err := os.process_exec({command = {
        ODIN_EXE, "build", pkg,
        fmt.tprintf("-out:%s", path),
        "-debug", "-build-mode:dll",
        "-o:minimal",
    }}, allocator = context.temp_allocator)

    if stdout != nil {
        fmt.println(string(stdout))
    }

    if stderr != nil {
        fmt.eprintln(string(stderr))
    }

    if err != nil {
        log.errorf("Failed to run Odin compiler: %v", err)
        return false
    }

    if state.exit_code != 0 {
        log.errorf("Odin compiler failed with exit code %i", state.exit_code)
        return false
    }

    return true
}

clean :: proc(pkg_name: string) {
    extensions := [5]string{DLL_EXT, ".pdb", ".exp", ".lib", ".rdi"}
    for ext in extensions {
        files, err := os.glob(fmt.tprintf("%s*%s", pkg_name, ext), context.temp_allocator)
        if err != nil {
            log.warnf("Clean failed to glob for %q", ext)
            continue
        }
        for path in files {
            if err = os.remove(path); err != nil {
                log.warnf("Failed to clean %q: %v", path, err)
            }
        }
    }
}

find_latest_dll :: proc(pkg_name: string) -> (result: File, ok: bool) {
    files, err := os.glob(fmt.tprintf("%s*%s", pkg_name, DLL_EXT), context.temp_allocator)
    if err != nil {
        return {}, false
    }

    max_version := -1
    for path in files {
        base := os.base(path)
        if !strings.has_prefix(base, pkg_name) {
            continue
        }

        version_str := base[len(pkg_name):len(base)-len(DLL_EXT)]
        digits: int
        version, parsed := strconv.parse_int(version_str, 10, &digits)
        if !parsed || digits == 0 {
            continue
        }

        if version > max_version {
            max_version = version
            result = {path = path, version = version}
            ok = true
        }
    }
    return
}

run :: proc(pkg_name: string) -> bool {
    log.debugf("Looking for %q lib...", pkg_name)

    initial, found := find_latest_dll(pkg_name)
    if !found {
        log.errorf("Couldn't find initial lib for package %s", pkg_name)
        return false
    }

    log.debugf("Loading lib %q version %i", initial.path, initial.version)

    module, loaded := load_module(initial.path)
    if !loaded {
        log.errorf("Failed to load module %q for package %q", initial.path, pkg_name)
        return false
    }

    modules: [dynamic]dynlib.Library
    append(&modules, module.lib)

    current_version := initial.version
    prev_tick := time.tick_now()

    main_loop: for {
        curr_tick := time.tick_now()
        delta := time.duration_seconds(time.tick_diff(prev_tick, curr_tick))
        prev_tick = curr_tick

        assert(module.step != nil)
        if !module.step(delta) {
            break main_loop
        }

        new_file, found_new_file := find_latest_dll(pkg_name)
        if !found_new_file || new_file.version <= current_version {
            continue
        }

        log.debugf("Loading lib %q version %i", new_file.path, new_file.version)

        new_module, new_ok := load_module(new_file.path)
        if !new_ok {
            // Wait, failure means we might be compiling
            time.sleep(50*time.Millisecond)
            continue
        }

        log.infof("Loaded %q", new_file.path)
        append(&modules, new_module.lib)

        assert(module.hotreload != nil)
        assert(new_module.hotreload != nil)

        old_state, old_hash := module.hotreload(nil)

        if old_state == nil {
            log.errorf("Expected non-nil state")
            return false
        }

        init_state, new_hash := new_module.hotreload(old_state)

        if init_state != nil {
            log.errorf("Expected initial state pointer to be nil. Make sure you are not initializing extra states in main or @init procs")
            return false
        }

        if old_hash != new_hash {
            log.errorf("Expected type hashes to be equal. You must not change your data when hot reloading.")
            return false
        }

        // Patch state pointers
        for id in Patch_Pointer_ID {
            if new_module.patch_ptrs[id] == nil || module.patch_ptrs[id] == nil {
                continue
            }
            new_module.patch_ptrs[id]^ = module.patch_ptrs[id]^
        }

        module = new_module
        current_version = new_file.version
    }

    for lib in modules {
        if !dynlib.unload_library(lib) {
            log.warn("Failed to unload lib")
        }
    }

    return true
}

load_module :: proc(path: string) -> (result: Module, ok: bool) {
    lib, loaded := dynlib.load_library(path)
    if !loaded {
        log.errorf("Failed to load library %s: %s", path, dynlib.last_error())
        return {}, false
    }

    defer if !ok {
        unload_ok := dynlib.unload_library(lib)
        if !unload_ok {
            log.warnf("Failed to unload library %q", path)
        }
    }

    step_ptr, step_ok := dynlib.symbol_address(lib, "step")
    hotreload_ptr, hotreload_ok := dynlib.symbol_address(lib, "hotreload")

    if !step_ok {
        log.error("Could not find step() proc. Make sure it's exported")
    }

    if !hotreload_ok {
        log.error("Could not find hotreload() proc. Make sure it's exported")
    }

    if !step_ok || !hotreload_ok {
        return {}, false
    }

    assert(step_ptr != nil)
    assert(hotreload_ptr != nil)

    patch_ptrs: [Patch_Pointer_ID]^rawptr
    for id in Patch_Pointer_ID {
        name := fmt.tprint(id)
        state_ptr, state_ok := dynlib.symbol_address(lib, name)
        if state_ok {
            patch_ptrs[id] = cast(^rawptr)state_ptr
        }
    }

    return Module{
        lib = lib,
        step = auto_cast step_ptr,
        hotreload = auto_cast hotreload_ptr,
        patch_ptrs = patch_ptrs,
    }, true
}

pause_and_exit :: proc(code: int = 1) -> ! {
    fmt.println("Press Enter to exit...")
    buf: [1]u8
    os.read(os.stdin, buf[:])
    os.exit(code)
}
