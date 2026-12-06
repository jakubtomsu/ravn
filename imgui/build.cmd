@echo off
if not defined VSCMD_VER (
    echo Error: This script must be run from a Visual Studio Developer Command Prompt.
    exit /b 1
)

cl /c /Od /Zi /MTd /Iimgui /DIMGUI_DISABLE_OBSOLETE_FUNCTIONS ^
    imgui_unity_build.cpp dear_bindings/dcimgui.cpp dear_bindings/dcimgui_internal.cpp
lib /OUT:imgui_windows_x86_64.lib imgui_unity_build.obj dcimgui.obj dcimgui_internal.obj
del imgui_unity_build.obj
del dcimgui.obj
del dcimgui_internal.obj
