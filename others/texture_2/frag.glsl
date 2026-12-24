#version 300 es
precision highp float;

in vec3 vNormal;
in vec3 vPosition;
in vec2 v_uv;

uniform vec3 lightPosition;
uniform vec3 lightColor;
uniform vec3 objectColor;

uniform sampler2D u_texture;

out vec4 fragColor;

void main() {
    vec3 normal = normalize(vNormal);
    vec3 lightDir = normalize(lightPosition - vPosition);
    
    float diff = max(dot(normal, lightDir), 0.0);
    vec3 diffuse = diff * lightColor;

    vec2 tiledUV = fract(v_uv * 2.0);
    vec4 tex = texture(u_texture, tiledUV);

    vec3 result = diffuse * tex.xyz;
    fragColor = vec4(result, 1.0);
}
