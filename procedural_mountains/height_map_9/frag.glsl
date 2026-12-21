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
    vec3 sandColor = vec3(0.90, 0.80, 0.50);
    vec3 grassColor = vec3(0.15, 0.55, 0.18);
    vec3 snowColor = vec3(0.92, 0.94, 0.98);
    vec3 dirtColor = vec3(0.45, 0.28, 0.12);

    float sandStart = 0.5;
    float sandEnd = 1.1;
    float grassStart = 2.5;
    float grassEnd = 3.4;

    float slopeStart = 0.4;
    float slopeEnd = 0.55;

    // TODO:
    // 1) Build a height-based biome color from vPosition.y:
    //    sand (low) -> grass (mid) -> snow (high), using the smoothstep ranges above.
    // 2) Then blend toward dirtColor on steep slopes with slopeStart/slopeEnd.
    float height = vPosition.y;

    vec3 heightColor = sandColor;
    heightColor = mix(heightColor, grassColor, smoothstep(sandStart, sandEnd, height));
    heightColor = mix(heightColor, snowColor, smoothstep(grassStart, grassEnd, height));
    float slope = 1.0 - abs(normal.y);
    float slopeT = smoothstep(slopeStart, slopeEnd, slope);
    vec3 baseColor = mix(heightColor, dirtColor, slopeT);

    vec3 result = lighting * baseColor;
    fragColor = vec4(result, 1.0);
}
