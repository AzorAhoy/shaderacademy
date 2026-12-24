#version 300 es
precision mediump float;

uniform sampler2D u_texture;

in vec2 v_uv;
out vec4 fragColor;

void main() {
    // Sample the texture
    vec4 color = texture(u_texture, v_uv);
    
    // TODO: Convert to sepia
    float R = color.r;
    float G = color.g;
    float B = color.b;
    vec4 sepia = color;
    sepia.r = 0.393*R + 0.769*G + 0.189*B;
    sepia.g = 0.349*R + 0.686*G + 0.168*B;
    sepia.b = 0.272*R + 0.534*G + 0.131*B;

    fragColor = sepia;
}