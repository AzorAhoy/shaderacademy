#version 300 es
precision mediump float;

uniform sampler2D u_texture1;
uniform sampler2D u_texture2;
uniform sampler2D u_mask;

in vec2 v_uv;
out vec4 fragColor;

void main() {
    float m = texture(u_mask, v_uv).r;
    vec4 a = texture(u_texture1, v_uv);
    vec4 b = texture(u_texture2, v_uv);
    fragColor = mix(b, a, m);
}
