// The Metal version of shadow.frag, which documents it; the two must compute the same.
#include <metal_stdlib>
using namespace metal;

struct Shadow {
    float4 light;
    float4 color;
    float4 bounds;
};

struct FragmentIn {
    float4 color [[user(locn0)]];
    float2 uv [[user(locn1)]];
    float4 position [[position]];
};

constant int maximumSteps = 4096;

static bool shadowed(float2 pixel, constant Shadow& shadow, texture2d<float> casters, sampler casterSampler) {
    float2 toLight = shadow.light.xy - pixel;
    float near = 0.0;
    float far = 1.0;
    for (int axis = 0; axis < 2; axis++) {
        if (abs(toLight[axis]) < 0.0001) {
            if (pixel[axis] < shadow.bounds[axis] || pixel[axis] > shadow.bounds[axis + 2]) { return false; }
        } else {
            float a = (shadow.bounds[axis] - pixel[axis]) / toLight[axis];
            float b = (shadow.bounds[axis + 2] - pixel[axis]) / toLight[axis];
            near = max(near, min(a, b));
            far = min(far, max(a, b));
        }
    }
    float distance = length(toLight);
    near = max(near, 1.0 / max(distance, 1.0));
    if (near > far) { return false; }
    int steps = min(int(ceil((far - near) * distance)) + 1, maximumSteps);
    for (int index = 0; index < steps; index++) {
        float along = near + (far - near) * (float(index) + 0.5) / float(steps);
        float2 point = pixel + toLight * along;
        if (casters.sample(casterSampler, point / shadow.light.zw, level(0.0)).a > 0.5) { return true; }
    }
    return false;
}

fragment float4 main0(FragmentIn in [[stage_in]], constant Shadow& shadow [[buffer(0)]],
                      texture2d<float> u_texture [[texture(0)]], sampler u_sampler [[sampler(0)]]) {
    bool hidden = shadowed(in.position.xy, shadow, u_texture, u_sampler);
    return float4(shadow.color.rgb, hidden ? shadow.color.a : 0.0);
}
