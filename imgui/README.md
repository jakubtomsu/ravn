# RAVN Dear Imgui

Includes Dear ImGui bindings, platform and a GPU backend. Supports WASM builds.

To set up, run this command which clones the necessary files and compiles them:
```
cd imgui
odin run build
```

In case you want to rebuild shaders, run:
```
cd ravn
odin run shaderc -- imgui\imgui_impl_gpu -targets:DXBC,WGSL -release
```
