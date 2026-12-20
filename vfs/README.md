# RAVN VFS

Implements a simple, in-memory, additive virtual file system.

This lets you use the same asset loading code regardless of where the actual file data exists. This means you can for example load assets straight from disk in debug builds, and `#load`/`#load_directory` the files in web builds.

The usage looks like this:
- `vfs.make()` initializes an empty FS, ideally with your arena allocator
- `vfs.add_*` registers file byte slices to a particular file name
- `vfs.read_file()` gives you the file data.

Eventually, other RAVN packages should support VFS directly, as an alternative to `load_from_path`-like procedures that load from the OS.

See the triangle example for a basic VFS usage for loading shaders.
