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
        no_audio:   bool `usage:"Disables bundling ravn_webaudio.js"`,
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

    command := make([dynamic]string, context.temp_allocator)
    append(&command,
        ODIN_EXE, "build", args.path,
        "-target:js_wasm32",
        "-o:minimal",
        fmt.tprintf("-out:%s/main.wasm", args.out),
        fmt.tprintf("-extra-linker-flags:\"--export-table --import-memory --initial-memory=%d --max-memory=%d\"",
            INITIAL_PAGES*PAGE_SIZE,
            MAX_PAGES*PAGE_SIZE,
        ),
    )

    if args.debug {
        append(&command, "-debug")
    }

    if args.release {
        append(&command, "-define:RELEASE=true")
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

    _write_file(fmt.tprintf("%s/odin.js", args.out), #load(ODIN_ROOT + "/core/sys/wasm/js/odin.js"))
    _write_file(fmt.tprintf("%s/wgpu.js", args.out), #load(ODIN_ROOT + "/vendor/wgpu/wgpu.js"))
    _write_file(fmt.tprintf("%s/ravn_platform.js", args.out), #load("../platform/ravn_platform.js"))
    if !args.no_audio {
        _write_file(fmt.tprintf("%s/ravn_webaudio.js", args.out), #load("../audio/ravn_webaudio.js"))
    }

    html := HTML
    html, _ = strings.replace_all(html, "__max_mem_pages", fmt.tprintf("%d", MAX_PAGES))
    html, _ = strings.replace_all(html, "__initial_mem_pages", fmt.tprintf("%d", INITIAL_PAGES))
    html, _ = strings.replace_all(html, "__title", args.title)
    html, _ = strings.replace_all(html, "__ravn_webaudio", args.no_audio ? "" : "<script src=\"ravn_webaudio.js\"></script>")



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

HTML :: #load("index_template.html", string)
