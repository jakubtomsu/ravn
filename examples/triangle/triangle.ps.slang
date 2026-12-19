#include "triangle.slang"

float4 ps_main(Vert_Out vert) : SV_Target {
    return vert.col;
}