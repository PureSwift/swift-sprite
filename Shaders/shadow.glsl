// Draws a light's shadows for OpenGL, as shadow.frag does for SDL's GPU renderer; the two must
// compute the same. Written in SpriteKit's shader dialect, which
// Sources/SpriteGLSL/SpriteShaderSource.swift turns into GLSL 1.20 or GLSL ES 1.00; u_texture is
// the layer of casters itself, stored top row first, and the color written is premultiplied.

// The most steps a ray takes toward the light; GLSL ES defines fewer, stretching each step.
#ifndef SPRITE_SHADOW_STEPS
#define SPRITE_SHADOW_STEPS 4096
#endif

// xy: the light, in render target pixels (y down); zw: the render target's size.
uniform vec4 shadow_light;
// The shadow color, not premultiplied.
uniform vec4 shadow_color;
// The pixels the casters cover: minimum xy, maximum zw.
uniform vec4 shadow_bounds;
// The pixel row of gl_FragCoord, counting down from the top: x + y * gl_FragCoord.y.
uniform vec2 sprite_fragment_row;

bool shadowed(vec2 pixel) {
    vec2 toLight = shadow_light.xy - pixel;
    float near = 0.0;
    float far = 1.0;
    for (int axis = 0; axis < 2; axis++) {
        float position = axis == 0 ? pixel.x : pixel.y;
        float direction = axis == 0 ? toLight.x : toLight.y;
        float low = axis == 0 ? shadow_bounds.x : shadow_bounds.y;
        float high = axis == 0 ? shadow_bounds.z : shadow_bounds.w;
        if (abs(direction) < 0.0001) {
            if (position < low || position > high) { return false; }
        } else {
            float a = (low - position) / direction;
            float b = (high - position) / direction;
            near = max(near, min(a, b));
            far = min(far, max(a, b));
        }
    }
    float distance = length(toLight);
    near = max(near, 1.0 / max(distance, 1.0));
    if (near > far) { return false; }
    int steps = int(min(ceil((far - near) * distance) + 1.0, float(SPRITE_SHADOW_STEPS)));
    for (int index = 0; index < SPRITE_SHADOW_STEPS; index++) {
        if (index >= steps) { break; }
        float along = near + (far - near) * (float(index) + 0.5) / float(steps);
        vec2 point = pixel + toLight * along;
        if (texture2D(u_texture, point / shadow_light.zw).a > 0.5) { return true; }
    }
    return false;
}

void main() {
    vec2 pixel = vec2(gl_FragCoord.x, sprite_fragment_row.x + sprite_fragment_row.y * gl_FragCoord.y);
    float alpha = shadowed(pixel) ? shadow_color.a : 0.0;
    gl_FragColor = vec4(shadow_color.rgb * alpha, alpha);
}
