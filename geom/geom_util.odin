package ravn_geom

import "base:intrinsics"

// Assumes it is already normalized
@(require_results)
quat_inv_fast :: #force_inline proc "contextless" (q: quaternion128) -> quaternion128 {
    return conj(q)
}


USE_FMA :: intrinsics.has_target_feature("fma")

@(require_results)
dot_simd :: #force_inline proc "contextless" (a, b: [3]#simd[LANES]f32) -> #simd[LANES]f32 {
    when USE_FMA {
        return intrinsics.fused_mul_add(
            a.x, b.x,
            intrinsics.fused_mul_add(
                a.y, b.y,
                a.z * b.z,
            ),
        )
    } else {
        ab := a * b
        return ab.x + ab.y + ab.z
    }
}

@(require_results)
cross_simd :: #force_inline proc "contextless" (a, b: [3]#simd[LANES]f32) -> [3]#simd[LANES]f32 {
    when USE_FMA {
        sub := -b.yzx*a.zxy
        return {
            intrinsics.fused_mul_add(a.y, b.z, sub.x),
            intrinsics.fused_mul_add(a.z, b.x, sub.y),
            intrinsics.fused_mul_add(a.x, b.y, sub.z),
        }
    } else {
	    return a.yzx*b.zxy - b.yzx*a.zxy
    }
}

@(require_results)
length2_simd :: #force_inline proc "contextless" (a: [3]#simd[LANES]f32) -> #simd[LANES]f32 {
    when USE_FMA {
        return intrinsics.fused_mul_add(
            a.x, a.x,
            intrinsics.fused_mul_add(
                a.y, a.y,
                a.z * a.z,
            ),
        )
    } else {
        aa := a * a
        return aa.x + aa.y + aa.z
    }
}
