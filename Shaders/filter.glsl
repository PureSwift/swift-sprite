// Filters an effect node's image for OpenGL, as filter.frag does for SDL's GPU renderer; the two
// must compute the same. Written in SpriteKit's shader dialect, which
// Sources/SpriteGLSL/SpriteShaderSource.swift turns into GLSL 1.20 or GLSL ES 1.00; u_texture
// holds premultiplied color, and so does the color written, multiplied by the premultiplied
// v_color_mix.

// The farthest a blur reaches, in pixels each way; GLSL ES defines less.
#ifndef SPRITE_BLUR_REACH
#define SPRITE_BLUR_REACH 256
#endif

// x: 0 to transform colors, 1 to blur; y: the blur's standard deviation in pixels; zw: one
// pixel along the blur's axis, in texture coordinates.
uniform vec4 filter_parameters;
// The color transform, applied to unpremultiplied color: rows of a matrix, then a bias, then
// a power in x.
uniform vec4 filter_rows[4];
uniform vec4 filter_bias;
uniform vec4 filter_power;

void main() {
    vec4 color;
    if (filter_parameters.x > 0.5) {
        float sigma = max(filter_parameters.y, 0.0001);
        float reach = min(ceil(sigma * 3.0), float(SPRITE_BLUR_REACH));
        color = vec4(0.0);
        float total = 0.0;
        for (int index = -SPRITE_BLUR_REACH; index <= SPRITE_BLUR_REACH; index++) {
            float offset = float(index);
            if (abs(offset) > reach) { continue; }
            float weight = exp(-offset * offset / (2.0 * sigma * sigma));
            color += texture2D(u_texture, v_tex_coord + filter_parameters.zw * offset) * weight;
            total += weight;
        }
        color /= total;
    } else {
        vec4 texel = texture2D(u_texture, v_tex_coord);
        vec4 straight = texel.a > 0.0 ? vec4(texel.rgb / texel.a, texel.a) : vec4(0.0);
        vec4 transformed = vec4(dot(filter_rows[0], straight), dot(filter_rows[1], straight),
                                dot(filter_rows[2], straight), dot(filter_rows[3], straight)) + filter_bias;
        transformed = pow(clamp(transformed, 0.0, 1.0), vec4(filter_power.x, filter_power.x, filter_power.x, 1.0));
        color = vec4(transformed.rgb * transformed.a, transformed.a);
    }
    gl_FragColor = color * v_color_mix;
}
