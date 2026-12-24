#include "triangle.slang"

float4 ps_main(Vert_Out vert) : SV_Target {
    return vert.col * float4(1, 1, 1, 0.1);
}