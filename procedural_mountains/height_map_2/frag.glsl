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

    // Height from the height map (0.0 = low, 1.0 = high)
    float height = texture(u_texture, v_uv).r;

    // Colors for different height bands
    vec3 deepWaterColor = vec3(0.0, 0.05, 0.25);
    vec3 waterColor    = vec3(0.0, 0.2, 0.6);
    vec3 sandColor     = vec3(0.9, 0.8, 0.5);
    vec3 grassColor    = vec3(0.1, 0.6, 0.2);
    vec3 rockColor     = vec3(0.5, 0.5, 0.5);
    vec3 snowColor     = vec3(0.95, 0.95, 1.0);

    vec3 baseColor;

    if (height < 0.25) {
        // TODO:Deep ocean -> shallow water
        float t = smoothstep(0.0, 0.25, height);
        baseColor = mix(deepWaterColor, waterColor, t);
    } else if (height < 0.35) {
        // TODO:Water -> sand (beaches)
        float t = smoothstep(0.25, 0.35, height);
        baseColor = mix(waterColor, sandColor, t);
    } else if (height < 0.6) {
        // TODO:Sand -> grass (plains)
        float t = smoothstep(0.35, 0.6, height);
        baseColor = mix(sandColor, grassColor, t);
    } else if (height < 0.8) {
        // TODO:Grass -> rock (mountain slopes)
        float t = smoothstep(0.6, 0.8, height);
        baseColor = mix(grassColor, rockColor, t);
    } else {
        // TODO:Rock -> snow (peaks)
        float t = smoothstep(0.8, 1.0, height);
        baseColor = mix(rockColor, snowColor, t);
    }

    vec3 result = diffuse * baseColor;
    fragColor = vec4(result, 1.0);
}
