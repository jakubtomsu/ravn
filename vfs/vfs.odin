#+vet explicit-allocators shadowing unused
package ravn_vfs

import "base:builtin"
import "core:fmt"
import "core:log"
import "base:runtime"
import "core:os"
import "core:strings"

VFS :: struct {
    files:      map[string][]byte,
    allocator:  runtime.Allocator,
}

// Initializes an empty file system. It is recommended to use an arena-based allocator.
make :: proc(allocator := context.allocator) -> VFS {
    return {
        files = builtin.make_map_cap(map[string][]byte, 64, allocator),
        allocator = allocator,
    }
}

// MARK: File access

// Checks if a file exists
@(require_results)
is_file :: proc(fs: VFS, path: string, loc := #caller_location) -> bool {
    assert(fs.allocator != {}, "VFS allocator must be initialized before use", loc=loc)
    npath := norm_path(path, context.temp_allocator)
    _, file_ok := fs.files[npath]
    return file_ok
}

// Returns slice of the file data. Fast, all loading happens when files are added.
@(require_results)
read_file :: proc(fs: VFS, path: string, loc := #caller_location) -> ([]byte, bool) {
    assert(fs.allocator != {}, "VFS allocator must be initialized before use", loc=loc)
    npath := norm_path(path, context.temp_allocator)
    return fs.files[npath]
}


// MARK: Mounting
// These procedures let you additively register data into the file system.

// Registers a slice of bytes into the file system. Replaces any previous entries.
add_file_data :: proc(fs: ^VFS, path: string, data: []byte, loc := #caller_location) {
    assert(fs.allocator != {}, "VFS allocator must be initialized before use", loc=loc)
    npath := norm_path(path, fs.allocator)
    fs.files[npath] = data
}

// Reads a file from the OS file system and registers the data
add_file :: proc(fs: ^VFS, path: string, loc := #caller_location) -> bool {
    assert(fs.allocator != {}, "VFS allocator must be initialized before use", loc=loc)

    data, data_err := os.read_entire_file_from_path(path, fs.allocator, loc=loc)
    if data_err != nil {
        log.errorf("Failed to read file %q data: %v", path, data_err)
        return false
    }

    add_file_data(fs, path, data, loc=loc)
    return true
}

// Adds all files in a directory.
add_dir :: proc(fs: ^VFS, path: string, loc := #caller_location) -> bool {
    assert(fs.allocator != {}, "VFS allocator must be initialized before use", loc=loc)

    files, files_err := os.read_directory_by_path(path, -1, context.temp_allocator)
    if files_err != nil {
        log.errorf("Failed to read directory %q: %v", path, files_err)
        return false
    }

    all_ok := true
    for file in files {
        if file.type != .Regular {
            continue
        }
        data, data_err := os.read_entire_file_from_path(file.fullpath, fs.allocator)
        if data_err != nil {
            log.errorf("Failed to read file %q from directory %q: %v", file.name, path, data_err)
            all_ok = false
            continue
        }

        add_file_data(fs, fmt.tprintf("%s/%s", path, file.name), data, loc=loc)
    }

    return all_ok
}

// Adds all files of a directory baked into the executable. Useful for WASM builds.
add_const_dir :: proc(fs: ^VFS, files: []runtime.Load_Directory_File, prefix: string = ".", loc := #caller_location) {
    for file in files {
        add_file_data(fs, fmt.tprintf("%s/%s", prefix, file.name), file.data, loc=loc)
    }
}



// MARK: Util

@(require_results)
norm_path :: proc(path: string, allocator := context.temp_allocator) -> string {
    path := path
    if strings.has_prefix(path, "./") {
        path = path[2:]
    }
    res, _ := strings.replace_all(path, "\\", "/", context.temp_allocator)
    res, _ = strings.replace_all(path, "//", "/", context.temp_allocator)
    return strings.to_lower(res, allocator)
}
