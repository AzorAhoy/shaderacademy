#version 300 es
precision highp float;

in vec3 position;
in vec3 normal;
in vec2 uv;

uniform mat4 world;
uniform mat4 worldView;
uniform mat4 worldViewProjection;

uniform sampler2D u_texture;

out vec3 vNormal;
out vec3 vPosition;
out vec2 v_uv;

void main() {
    // Create a copy of the position that we'll modify
    vec3 modifiedPosition = position;

    // Make sure you use these parameters:
    float zPositionBottom = 2.0;
    float zPositionTop = -2.0;

    // TODO: Modify modifiedPosition to create a mountain:
    float value = texture(u_texture, uv).r;
    modifiedPosition.z += mix(zPositionBottom, zPositionTop, value);

    vec4 worldPos = world * vec4(modifiedPosition, 1.0);

    vPosition = worldPos.xyz;
    vNormal = normalize(mat3(world) * normal);
    v_uv = uv;

    gl_Position = worldViewProjection * vec4(modifiedPosition, 1.0);
}
