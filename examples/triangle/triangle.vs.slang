#include "triangle.slang"

struct Vert_In {
    float3 pos : TEXCOORD0;
    float4 col : TEXCOORD1;
};

Vert_Out vs_main(Vert_In vert) {
    Vert_Out o;
    o.pos = float4(vert.pos, 1.0);
    o.col = vert.col;
    return o;
}