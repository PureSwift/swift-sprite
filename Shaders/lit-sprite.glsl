// Lights a sprite for OpenGL, as lit-sprite.frag does for SDL's GPU renderer; the two must
// compute the same. Written in SpriteKit's shader dialect, which
// Sources/SpriteGLSL/SpriteShaderSource.swift turns into GLSL 1.20 or GLSL ES 1.00, so textures
// are premultiplied, stored bottom row first, and the color written is premultiplied.
// Scripts/compile-shaders.sh embeds it in Sources/SpriteGLSL/LitSpriteShading+Source.swift.

uniform sampler2D lit_normal;

// rgb: light reaching the sprite from every direction; a: how many pixels above the sprite
// the lights shine from.
uniform vec4 lit_ambient;
// Two per light: position in render target pixels (y down) and falloff radius in pixels
// (0 for none); then color.
uniform vec4 lit_lights[16];
// Normal map coordinates, with y running down: uv * xy + zw.
uniform vec4 lit_normal_mapping;
// Rotation cosine and sine, light count, and 1 with a normal map.
uniform vec4 lit_parameters;
// xy: how much a pixel across and down counts toward a light's distance.
uniform vec4 lit_distance_scale;
// The pixel row of gl_FragCoord, counting down from the top: x + y * gl_FragCoord.y.
uniform vec2 sprite_fragment_row;

// Measured from SpriteKit: lights add a white highlight where they reflect toward the viewer.
const float shininess = 16.0;
const float highlightStrength = 0.255;

void main() {
    vec4 shaded = SKDefaultShading();
    vec3 base = shaded.a > 0.0 ? shaded.rgb / shaded.a : vec3(0.0);
    vec3 normal = vec3(0.0, 0.0, 1.0);
    if (lit_parameters.w > 0.5) {
        vec2 uv = vec2(v_tex_coord.x, 1.0 - v_tex_coord.y) * lit_normal_mapping.xy + lit_normal_mapping.zw;
        vec3 mapped = texture2D(lit_normal, vec2(uv.x, 1.0 - uv.y)).xyz * 2.0 - 1.0;
        normal = normalize(vec3(lit_parameters.x * mapped.x - lit_parameters.y * mapped.y,
                                lit_parameters.y * mapped.x + lit_parameters.x * mapped.y, mapped.z));
    }
    vec2 pixel = vec2(gl_FragCoord.x, sprite_fragment_row.x + sprite_fragment_row.y * gl_FragCoord.y);
    vec3 light = lit_ambient.rgb;
    float highlight = 0.0;
    int count = int(lit_parameters.z);
    for (int index = 0; index < 8; index++) {
        if (index >= count) { break; }
        vec4 placement = lit_lights[2 * index];
        // Pixel rows run down; the surface's y runs up.
        vec3 toLight = vec3((placement.x - pixel.x) * lit_distance_scale.x,
                           (pixel.y - placement.y) * lit_distance_scale.y, lit_ambient.a);
        float distance = length(toLight);
        vec3 direction = toLight / distance;
        float ratio = placement.z / distance;
        float strength = placement.z > 0.0 ? min(1.0, ratio * ratio) : 1.0;
        light += lit_lights[2 * index + 1].rgb * max(dot(normal, direction), 0.0) * strength;
        vec3 reflected = reflect(-direction, normal);
        highlight += pow(max(reflected.z, 0.0), shininess) * highlightStrength * strength;
    }
    gl_FragColor = vec4(min(base * light + highlight * shaded.a, vec3(1.0)) * shaded.a, shaded.a);
}
