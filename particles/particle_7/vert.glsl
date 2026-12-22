#version 300 es
precision highp float;

in vec3 position;
in vec3 normal;
in vec2 uv;

uniform mat4 world;
uniform mat4 worldView;
uniform mat4 worldViewProjection;
uniform float u_time;
uniform float u_maxTime;

out vec3 vNormal;
out vec3 vPosition;
out vec2 v_uv;

void main() {
    // TODO: Calculate animation progress (0 to 1)
    float progress = u_time / u_maxTime;
    float fallSpeed = 10.0;
    
    //TODO: Move particle from positive Y to negative Y (straight down)
    vec3 animatedPosition = position;
    animatedPosition.y -= progress* fallSpeed;

    vec4 worldPos = world * vec4(animatedPosition, 1.0);
    vPosition = worldPos.xyz;
    vNormal = normalize(mat3(world) * normal);
    v_uv = uv;
    gl_Position = worldViewProjection * vec4(animatedPosition, 1.0);
}
