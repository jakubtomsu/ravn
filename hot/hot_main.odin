package ravn_hot

import "core:log"
import "core:debug/trace"
import "core:os"
import "core:flags"
import "core:strings"

// Hotreload util
main :: proc() {
    context.assertion_failure_proc = trace.assertion_failure_proc
    context.logger = log.create_console_logger()

    Args :: struct {
        path:   string `args:"pos=0" usage:"Path to an odin package. Defaults to current working dir"`,
        run:    bool `usage:"Compile and run the app. Otherwise just build"`
    }

    args: Args
    flags.parse_or_exit(&args, os.args)

    pkg_name := args.path
    if args.path == "" {
        args.path = "."

        dir, err := os.get_working_directory(context.temp_allocator)
        if err != nil {
            log.error("Could not get current working directory. Try providing an explicit package path")
            pause_and_exit()
        }
        pkg_name = dir
    }

    pkg_name = strings.trim_suffix(pkg_name, "/")
    pkg_name = strings.trim_suffix(pkg_name, "\\")
    slash := max(strings.last_index_byte(pkg_name, '/'), strings.last_index_byte(pkg_name, '\\'))
    if slash >= 0 {
        pkg_name = pkg_name[slash+1:]
    }

    log.infof("Package: %q", pkg_name)

    if args.run {
        log.infof("Cleaning %q ...", pkg_name)
        clean(pkg_name)
    }

    target_version := 0
    if !args.run {
        latest_file, latest_ok := find_latest_dll(pkg_name)
        if latest_ok {
            target_version = latest_file.version + 1
        }
    }

    log.infof("Compiling %q version %i ...", pkg_name, target_version)

    if !compile(args.path, pkg_name, target_version) {
        log.error("Failed to compile")
        pause_and_exit()
    }

    if args.run {
        log.infof("Running %q ...", pkg_name)
    
        if !run(pkg_name) {
            log.error("Failed to run")
            pause_and_exit()
        }
    }

    log.info("Finished")
}
