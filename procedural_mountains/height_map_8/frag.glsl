#version 300 es
precision highp float;

in vec3 vNormal;
in vec3 vPosition;
in vec2 v_uv;

uniform vec3 lightPosition;
uniform vec3 lightColor;
uniform vec3 objectColor;

out vec4 fragColor;

void main() {
    // The vertex normal is still the flat plane normal — rebuild it from
    // the displaced surface using screen-space derivatives of vPosition.
    vec3 dx = dFdx(vPosition);
    vec3 dy = dFdy(vPosition);
    vec3 normal = normalize(cross(dx, dy));
    if (normal.y < 0.0) {
        normal = -normal;
    }

    vec3 lightDir = normalize(lightPosition - vPosition);
    float diff = max(dot(normal, lightDir), 0.0);
    vec3 diffuse = diff * lightColor;

    // Soft fill light so valleys / backfaces are not fully black
    float ambientStrength = 0.28;
    vec3 ambient = ambientStrength * lightColor;
    float skyFill = max(normal.y, 0.0) * 0.18;
    vec3 lighting = ambient + diffuse + skyFill * lightColor;

    // Make sure you use these parameters:
    vec3 grassColor = vec3(0.15, 0.55, 0.18);
    vec3 dirtColor = vec3(0.45, 0.28, 0.12);
    float slopeStart = 0.4;
    float slopeEnd = 0.55;

    // TODO: Color flat regions with grassColor and steep regions with dirtColor.
    // World up is +Y, so slope can be derived from the reconstructed normal.
    // Blend with smoothstep(slopeStart, slopeEnd, slope).
    // vec3 baseColor = objectColor;
    float slope = 1.0 - abs(normal.y);
    float t = smoothstep(slopeStart, slopeEnd, slope);
    vec3 baseColor = mix(grassColor, dirtColor, t);

    vec3 result = lighting * baseColor;
    fragColor = vec4(result, 1.0);
}
