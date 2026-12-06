// Filters an effect node's image for SDL's GPU renderer, as SpriteKit's Core Image filters do:
// a Gaussian blur along one axis, or a color transform. The texture holds premultiplied color,
// as offscreen layers do, and so does the output, multiplied by the vertex color. The Metal
// version, filter.metal, and the OpenGL one, filter.glsl, must compute the same.
// Scripts/compile-shaders.sh embeds this and the Metal version in
// Sources/SpriteSDL/FilterShader+Code.swift, and the OpenGL one in
// Sources/SpriteGLSL/FilterShading+Source.swift.
#version 450

layout(location = 0) in vec4 v_color;
layout(location = 1) in vec2 v_uv;
layout(location = 0) out vec4 o_color;

layout(set = 2, binding = 0) uniform sampler2D u_texture;

layout(set = 3, binding = 0, std140) uniform Filter {
    // x: 0 to transform colors, 1 to blur; y: the blur's standard deviation in pixels;
    // zw: one pixel along the blur's axis, in texture coordinates.
    vec4 parameters;
    // The color transform, applied to unpremultiplied color: rows of a matrix, then a bias,
    // then a power in x.
    vec4 rows[4];
    vec4 bias;
    vec4 power;
};

// Blurs reach at most this many pixels each way.
const int maximumReach = 256;

void main() {
    vec4 color;
    if (parameters.x > 0.5) {
        float sigma = max(parameters.y, 0.0001);
        int reach = min(int(ceil(sigma * 3.0)), maximumReach);
        color = vec4(0.0);
        float total = 0.0;
        for (int offset = -maximumReach; offset <= maximumReach; offset++) {
            if (offset < -reach || offset > reach) { continue; }
            float weight = exp(-float(offset * offset) / (2.0 * sigma * sigma));
            color += texture(u_texture, v_uv + parameters.zw * float(offset)) * weight;
            total += weight;
        }
        color /= total;
    } else {
        vec4 texel = texture(u_texture, v_uv);
        vec4 straight = texel.a > 0.0 ? vec4(texel.rgb / texel.a, texel.a) : vec4(0.0);
        vec4 transformed = vec4(dot(rows[0], straight), dot(rows[1], straight), dot(rows[2], straight),
                                dot(rows[3], straight)) + bias;
        transformed = pow(clamp(transformed, 0.0, 1.0), vec4(power.x, power.x, power.x, 1.0));
        color = vec4(transformed.rgb * transformed.a, transformed.a);
    }
    o_color = color * v_color;
}
