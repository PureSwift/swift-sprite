// The Metal version of filter.frag, which documents it; the two must compute the same.
#include <metal_stdlib>
using namespace metal;

struct Filter {
    float4 parameters;
    float4 rows[4];
    float4 bias;
    float4 power;
};

struct FragmentIn {
    float4 color [[user(locn0)]];
    float2 uv [[user(locn1)]];
    float4 position [[position]];
};

constant int maximumReach = 256;

fragment float4 main0(FragmentIn in [[stage_in]], constant Filter& filter [[buffer(0)]],
                      texture2d<float> u_texture [[texture(0)]], sampler u_sampler [[sampler(0)]]) {
    float4 color;
    if (filter.parameters.x > 0.5) {
        float sigma = max(filter.parameters.y, 0.0001);
        int reach = min(int(ceil(sigma * 3.0)), maximumReach);
        color = float4(0.0);
        float total = 0.0;
        for (int offset = -reach; offset <= reach; offset++) {
            float weight = exp(-float(offset * offset) / (2.0 * sigma * sigma));
            color += u_texture.sample(u_sampler, in.uv + filter.parameters.zw * float(offset)) * weight;
            total += weight;
        }
        color /= total;
    } else {
        float4 texel = u_texture.sample(u_sampler, in.uv);
        float4 straight = texel.a > 0.0 ? float4(texel.rgb / texel.a, texel.a) : float4(0.0);
        float4 transformed = float4(dot(filter.rows[0], straight), dot(filter.rows[1], straight),
                                    dot(filter.rows[2], straight), dot(filter.rows[3], straight)) + filter.bias;
        transformed = pow(clamp(transformed, 0.0, 1.0), float4(filter.power.x, filter.power.x, filter.power.x, 1.0));
        color = float4(transformed.rgb * transformed.a, transformed.a);
    }
    return color * in.color;
}
