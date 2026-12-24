#version 300 es
precision highp float;

in vec3 vNormal;
in vec3 vPosition;
in vec2 v_uv;

uniform vec3 objectColor;

uniform sampler2D u_texture;

out vec4 fragColor;

void main() {
    vec3 color = texture(u_texture, v_uv).rgb; //TODO: change color to use the palette instead.
    fragColor = vec4(color, 1.0);
}