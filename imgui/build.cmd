@echo off
setlocal

if not defined VSCMD_VER (
    echo Error: This script must be run from a Visual Studio Developer Command Prompt.
    exit /b 1
)

where clang++ >nul 2>&1 || (
    echo Error: clang++ not found in PATH. Install LLVM for Windows.
    exit /b 1
)

where odin.exe >nul 2>&1 || (
    echo Error: odin.exe not found in PATH.
    exit /b 1
)


echo Building native lib...

cl /c /Od /Zi /MTd /Iimgui /DIMGUI_DISABLE_OBSOLETE_FUNCTIONS ^
    imgui_unity_build.cpp dear_bindings/dcimgui.cpp dear_bindings/dcimgui_internal.cpp
lib /OUT:imgui_windows_x86_64.lib imgui_unity_build.obj dcimgui.obj dcimgui_internal.obj

del imgui_unity_build.obj
del dcimgui.obj
del dcimgui_internal.obj

echo Building WASM lib...

for /f "delims=" %%i in ('odin.exe root') do set "ODIN_DIR=%%i"

set "LIBC_SHIM_INC=%ODIN_DIR%vendor\libc-shim\include"
if not exist "%LIBC_SHIM_INC%\stdio.h" (
    echo Error: Could not find vendor\libc-shim\include at "%LIBC_SHIM_INC%".
    exit /b 1
)

set "WASM_LD=%ODIN_DIR%bin\wasm-ld.exe"
if not exist "%WASM_LD%" (
    echo Error: Could not find wasm-ld.exe at "%WASM_LD%".
    exit /b 1
)

set "CXXFLAGS=--target=wasm32 -O2 -ffreestanding -nostdlibinc -fno-exceptions -fno-rtti -fno-threadsafe-statics -isystem "%LIBC_SHIM_INC%" -Iimgui -DIMGUI_DISABLE_OBSOLETE_FUNCTIONS -DIMGUI_DISABLE_FILE_FUNCTIONS -DIMGUI_DISABLE_DEFAULT_SHELL_FUNCTIONS -DIMGUI_DISABLE_DEFAULT_ALLOCATORS -include imgui_wasm_shim.h"

clang++ %CXXFLAGS% -c imgui_unity_build.cpp -o imgui_unity_build.o || exit /b 1
clang++ %CXXFLAGS% -c dear_bindings/dcimgui.cpp -o dcimgui.o || exit /b 1
clang++ %CXXFLAGS% -c dear_bindings/dcimgui_internal.cpp -o dcimgui_internal.o || exit /b 1

if exist imgui_js_wasm32.o del imgui_js_wasm32.o
"%WASM_LD%" -r imgui_unity_build.o dcimgui.o dcimgui_internal.o -o imgui_js_wasm32.o || exit /b 1

@REM del imgui_unity_build.o dcimgui.o dcimgui_internal.o
echo Built imgui_js_wasm32.o successfully.