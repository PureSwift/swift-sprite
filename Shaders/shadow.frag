// Draws a light's shadows for SDL's GPU renderer, as SpriteKit does: a pixel is in shadow when
// an opaque pixel of a caster lies between it and the light, and it takes the shadow color by
// its alpha. The texture is a layer the size of the render target, holding the light's
// casters. The Metal version, shadow.metal, and the OpenGL one, shadow.glsl, must compute the
// same. Scripts/compile-shaders.sh embeds this and the Metal version in
// Sources/SpriteSDL/ShadowShader+Code.swift, and the OpenGL one in
// Sources/SpriteGLSL/ShadowShading+Source.swift.
#version 450

layout(location = 0) in vec4 v_color;
layout(location = 1) in vec2 v_uv;
layout(location = 0) out vec4 o_color;

layout(set = 2, binding = 0) uniform sampler2D u_texture;

layout(set = 3, binding = 0, std140) uniform Shadow {
    // xy: the light, in render target pixels (y down); zw: the render target's size.
    vec4 light;
    // The shadow color, not premultiplied.
    vec4 color;
    // The pixels the casters cover: minimum xy, maximum zw.
    vec4 bounds;
};

// Pixels a ray crosses are tested one apart, up to this many.
const int maximumSteps = 4096;

bool shadowed(vec2 pixel) {
    vec2 toLight = light.xy - pixel;
    float near = 0.0;
    float far = 1.0;
    // The part of the ray to the light within the casters' bounds.
    for (int axis = 0; axis < 2; axis++) {
        if (abs(toLight[axis]) < 0.0001) {
            if (pixel[axis] < bounds[axis] || pixel[axis] > bounds[axis + 2]) { return false; }
        } else {
            float a = (bounds[axis] - pixel[axis]) / toLight[axis];
            float b = (bounds[axis + 2] - pixel[axis]) / toLight[axis];
            near = max(near, min(a, b));
            far = min(far, max(a, b));
        }
    }
    float distance = length(toLight);
    // A pixel doesn't hide itself.
    near = max(near, 1.0 / max(distance, 1.0));
    if (near > far) { return false; }
    int steps = min(int(ceil((far - near) * distance)) + 1, maximumSteps);
    for (int index = 0; index < maximumSteps; index++) {
        if (index >= steps) { break; }
        float along = near + (far - near) * (float(index) + 0.5) / float(steps);
        vec2 point = pixel + toLight * along;
        if (textureLod(u_texture, point / light.zw, 0.0).a > 0.5) { return true; }
    }
    return false;
}

void main() {
    o_color = vec4(color.rgb, shadowed(gl_FragCoord.xy) ? color.a : 0.0);
}
