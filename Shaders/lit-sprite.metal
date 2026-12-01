// The Metal version of lit-sprite.frag, which documents it; the two must compute the same.
#include <metal_stdlib>
using namespace metal;

struct Lighting {
    float4 ambient;
    float4 lights[16];
    float4 normalMapping;
    float4 parameters;
    float4 distanceScale;
};

struct FragmentIn {
    float4 color [[user(locn0)]];
    float2 uv [[user(locn1)]];
    float4 position [[position]];
};

constant float shininess = 16.0;
constant float highlightStrength = 0.255;

fragment float4 main0(FragmentIn in [[stage_in]], constant Lighting& lighting [[buffer(0)]],
                      texture2d<float> u_texture [[texture(0)]], sampler u_sampler [[sampler(0)]],
                      texture2d<float> u_normal [[texture(1)]], sampler u_normalSampler [[sampler(1)]]) {
    float4 base = u_texture.sample(u_sampler, in.uv) * in.color;
    float3 normal = float3(0.0, 0.0, 1.0);
    float4 parameters = lighting.parameters;
    if (parameters.w > 0.5) {
        float3 mapped = u_normal.sample(u_normalSampler, in.uv * lighting.normalMapping.xy
                                        + lighting.normalMapping.zw).xyz * 2.0 - 1.0;
        normal = normalize(float3(parameters.x * mapped.x - parameters.y * mapped.y,
                                  parameters.y * mapped.x + parameters.x * mapped.y, mapped.z));
    }
    float3 light = lighting.ambient.rgb;
    float highlight = 0.0;
    int count = int(parameters.z);
    for (int index = 0; index < count; index++) {
        float4 placement = lighting.lights[2 * index];
        float3 toLight = float3((placement.x - in.position.x) * lighting.distanceScale.x,
                                (in.position.y - placement.y) * lighting.distanceScale.y, lighting.ambient.a);
        float distance = length(toLight);
        float3 direction = toLight / distance;
        float ratio = placement.z / distance;
        float strength = placement.z > 0.0 ? min(1.0, ratio * ratio) : 1.0;
        light += lighting.lights[2 * index + 1].rgb * max(dot(normal, direction), 0.0) * strength;
        float3 reflected = reflect(-direction, normal);
        highlight += pow(max(reflected.z, 0.0), shininess) * highlightStrength * strength;
    }
    return float4(min(base.rgb * light + highlight * base.a, float3(1.0)), base.a);
}
