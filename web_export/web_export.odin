package ravn_web_export

import "core:fmt"
import "core:os"
import "core:strings"
import "core:flags"
import "core:log"
import "core:debug/trace"

ODIN_EXE :: "odin"
PAGE_SIZE :: 65536
INITIAL_PAGES :: 2000
MAX_PAGES :: 65536

main :: proc() {
    context.assertion_failure_proc = trace.assertion_failure_proc
    context.logger = log.create_console_logger()

    Args :: struct {
        path:       string `args:"pos=0" usage:"Path to an odin package"`,
        title:      string `usage:"Title string"`,
        debug:      bool `usage:"Build with debug symbols"`,
        release:    bool `usage:"Release build"`,
        out:        string `usage:"Output directory path. ./web-build by default.`,
    }

    args: Args
    flags.parse_or_exit(&args, os.args)

    if args.path == "" {
        args.path = "."
    }

    if args.title == "" {
        args.title = "RAVN App"
    }

    if args.out == "" {
        args.out = "web-build"
    }

    if err := os.remove_all(args.out); err != nil {
        log.error("Failed to remove old files:", err)
    }

    if err := os.make_directory_all(args.out); err != nil {
        fmt.eprintln("Failed to create export directory:", err)
        os.exit(1)
    }

    linker_flags := fmt.tprintf(
        "--export-table --import-memory --initial-memory=%d --max-memory=%d",
        INITIAL_PAGES*PAGE_SIZE,
        MAX_PAGES*PAGE_SIZE,
    )

    if args.release && !args.debug {
        linker_flags = fmt.tprintf("%s --gc-sections --strip-all", linker_flags)
    }

    imgui_lib := "imgui/imgui_js_wasm32.a"
    if os.exists(imgui_lib) {
        linker_flags = fmt.tprintf("%s %s", linker_flags, imgui_lib)
    }

    command := make([dynamic]string, context.temp_allocator)
    append(&command,
        ODIN_EXE, "build", args.path,
        "-target:js_wasm32",
        "-o:size",
        "-show-system-calls",
        fmt.tprintf("-out:%s/main.wasm", args.out),
        fmt.tprintf("-extra-linker-flags:\"%s\"", linker_flags),
    )

    if args.debug {
        append(&command, "-debug")
    }

    if args.release {
        append(&command, "-define:RELEASE=true")
        // append(&command, "-disable-assert")
        append(&command, "-no-bounds-check")
        append(&command, "-no-type-assert")
    }

    state, stdout, stderr, err := os.process_exec({command = command[:]}, context.temp_allocator)

    if stdout != nil {
        fmt.println(string(stdout))
    }

    if stderr != nil {
        fmt.eprintln(string(stderr))
    }

    if err != nil {
        fmt.eprintln("Failed to execute odin build:", err)
        os.exit(1)
    }

    if state.exit_code != 0 {
        fmt.eprintln("odin build failed with exit code:", state.exit_code)
        os.exit(1)
    }

    html := HTML
    html, _ = strings.replace_all(html, "__max_mem_pages", fmt.tprintf("%d", MAX_PAGES))
    html, _ = strings.replace_all(html, "__initial_mem_pages", fmt.tprintf("%d", INITIAL_PAGES))
    html, _ = strings.replace_all(html, "__title", args.title)

    html, _ = strings.replace_all(html, "__odin_js", #load(ODIN_ROOT + "/core/sys/wasm/js/odin.js"))
    html, _ = strings.replace_all(html, "__wgpu_js", #load(ODIN_ROOT + "/vendor/wgpu/wgpu.js"))
    html, _ = strings.replace_all(html, "__ravn_platform_js", #load("../platform/ravn_platform.js"))
    html, _ = strings.replace_all(html, "__ravn_webaudio_js", #load("../audio/ravn_webaudio.js"))
    html, _ = strings.replace_all(html, "__ravn_webgpu_js", #load("../gpu/ravn_webgpu.js"))

    html = minify_basic(html)

    _write_file(fmt.tprintf("%s/index.html", args.out), transmute([]byte)html)

    abspath, _ := os.get_absolute_path(args.out, context.temp_allocator)
    fmt.printfln("Done exporting \"%s\"", abspath)
}


_write_file :: proc(dst: string, data: []byte) {
    if err := os.write_entire_file(dst, data); err != nil {
        fmt.eprintf("Failed to write %s\n", dst)
        os.exit(1)
    }
}

minify_basic :: proc(src: string, allocator := context.allocator) -> string {
    b := strings.builder_make(0, len(src), allocator)
    s := src
    for line in strings.split_lines_iterator(&s) {
        t := strings.trim_space(line)
        if len(t) == 0 || strings.has_prefix(t, "//") do continue
        strings.write_string(&b, t)
        strings.write_byte(&b, '\n')
    }
    return strings.to_string(b)
}

HTML :: #load("index_template.html", string)
