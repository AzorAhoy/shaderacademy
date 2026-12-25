#version 300 es
precision highp float;

uniform float u_time;
uniform float u_maxTime;

in vec3 vNormal;

out vec4 fragColor;

void main() {
    // Normalize the normal
    vec3 normal = normalize(vNormal);
    
    // Basic lighting - simple directional light
    vec3 lightDir = normalize(vec3(1.0, 1.0, 1.0));
    float diff = max(dot(normal, lightDir), 0.3);
    
    // Base color (blue)
    vec3 baseColor = vec3(0.2, 0.4, 0.8);
    
    // Target color (yellow)
    vec3 collapseColor = vec3(1.0, 0.8, 0.2);
    
    // TODO: Mix colors based on collapse progress and apply simple diffuse lighting
    // vec3 color = vec3(0.2, 0.3, 0.4);
    vec3 color = mix(baseColor, collapseColor, u_time / u_maxTime) * diff;

    fragColor = vec4(color, 1.0);
}