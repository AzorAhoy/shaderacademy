#version 300 es
precision highp float;

in vec3 position;
in vec3 normal;
in vec2 uv;

uniform mat4 world;
uniform mat4 worldViewProjection;
uniform float u_time;
uniform float u_maxTime;

out vec3 vNormal;
out vec3 vPosition;
out vec2 v_uv;

// Target position in model space where all vertices will collapse
const vec3 collapseTarget = vec3(1.0, 2.0, -2.0);

// Pseudo-random function based on vertex position
float random(vec3 pos) {
    return fract(sin(dot(pos.xyz, vec3(12.9898, 78.233, 45.164))) * 43758.5453);
}

void main() {
    // Get random value for this vertex (0.3 to 1.0 range to avoid very slow vertices)
    float randomValue = random(position) * 0.7 + 0.3;
    
    // Calculate progress based on time, maxTime, and random value
    // When u_time reaches u_maxTime, all vertices should be at the target
    float globalProgress = min(u_time / u_maxTime, 1.0);
    
    // TODO: Calculate individual vertex progress - vertices with higher random values move slower
    // float vertexProgress = 0.2;
    float vertexProgress = min(globalProgress / randomValue, 1.0);


    // TODO: Calculate interpolated position
    // vec3 modifiedPosition = position - vertexProgress;
    vec3 modifiedPosition = mix(position, collapseTarget, vertexProgress);
    
    // Transform to world space
    vec4 worldPos = world * vec4(modifiedPosition, 1.0);
    
    // Pass variables to fragment shader
    vPosition = worldPos.xyz;
    vNormal = normalize(mat3(world) * normal);
    v_uv = uv;
    
    // Final position
    gl_Position = worldViewProjection * vec4(modifiedPosition, 1.0);
}