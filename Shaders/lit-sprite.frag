// Lights a sprite for SDL's GPU renderer, as SpriteKit lights sprites with a lighting bit mask.
// The Metal version, lit-sprite.metal, must compute the same. Scripts/compile-shaders.sh
// compiles this to SPIR-V and embeds both in Sources/SpriteSDL/LitSpriteShader+Code.swift.
#version 450

layout(location = 0) in vec4 v_color;
layout(location = 1) in vec2 v_uv;
layout(location = 0) out vec4 o_color;

// SDL binds the sprite's texture first and the render state's normal map after it.
layout(set = 2, binding = 0) uniform sampler2D u_texture;
layout(set = 2, binding = 1) uniform sampler2D u_normal;

layout(set = 3, binding = 0, std140) uniform Lighting {
    // rgb: light reaching the sprite from every direction; a: how many pixels above the
    // sprite the lights shine from.
    vec4 ambient;
    // Two per light: position in render target pixels (y down) and falloff radius in pixels
    // (0 for none); then color.
    vec4 lights[16];
    // Normal map coordinates: uv * xy + zw.
    vec4 normalMapping;
    // Rotation cosine and sine, light count, and 1 with a normal map.
    vec4 parameters;
    // xy: how much a pixel across and down counts toward a light's distance.
    vec4 distanceScale;
};

// Measured from SpriteKit: lights add a white highlight where they reflect toward the viewer.
const float shininess = 16.0;
const float highlightStrength = 0.255;

void main() {
    vec4 base = texture(u_texture, v_uv) * v_color;
    vec3 normal = vec3(0.0, 0.0, 1.0);
    if (parameters.w > 0.5) {
        vec3 mapped = texture(u_normal, v_uv * normalMapping.xy + normalMapping.zw).xyz * 2.0 - 1.0;
        normal = normalize(vec3(parameters.x * mapped.x - parameters.y * mapped.y,
                                parameters.y * mapped.x + parameters.x * mapped.y, mapped.z));
    }
    vec3 light = ambient.rgb;
    float highlight = 0.0;
    int count = int(parameters.z);
    for (int index = 0; index < count; index++) {
        vec4 placement = lights[2 * index];
        // Pixel rows run down; the surface's y runs up.
        vec3 toLight = vec3((placement.x - gl_FragCoord.x) * distanceScale.x,
                            (gl_FragCoord.y - placement.y) * distanceScale.y, ambient.a);
        float distance = length(toLight);
        vec3 direction = toLight / distance;
        float ratio = placement.z / distance;
        float strength = placement.z > 0.0 ? min(1.0, ratio * ratio) : 1.0;
        light += lights[2 * index + 1].rgb * max(dot(normal, direction), 0.0) * strength;
        vec3 reflected = reflect(-direction, normal);
        highlight += pow(max(reflected.z, 0.0), shininess) * highlightStrength * strength;
    }
    o_color = vec4(min(base.rgb * light + highlight * base.a, vec3(1.0)), base.a);
}
