#version 300 es
precision highp float;

in vec3 position;
in vec3 normal;
in vec2 uv;

uniform mat4 world;
uniform mat4 worldView;
uniform mat4 worldViewProjection;

uniform float u_time;

out vec3 vNormal;
out vec3 vPosition;
out vec2 v_uv;

// Hash function for pseudo-random values
float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

// Simple value noise (one smooth octave)
float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);

    vec2 u = f * f * (3.0 - 2.0 * f);

    float a = hash(i);
    float b = hash(i + vec2(1.0, 0.0));
    float c = hash(i + vec2(0.0, 1.0));
    float d = hash(i + vec2(1.0, 1.0));

    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void main() {
    // Create a copy of the position that we'll modify
    vec3 modifiedPosition = position;

    // Make sure you use these parameters:
    float noiseFrequency = 4.0;
    float terrainHeight = 2.5;
    float persistence = 0.5;
    float lacunarity = 2.0;
    float maxOctaves = 4.0;
    float secondsPerOctave = 5.0;

    // TODO: Animate octave count from 1 to maxOctaves with u_time, then displace:
    float octaveCount = min(floor(u_time / secondsPerOctave) + 1.0, maxOctaves);

    float n = 0.0;
    float amplitude = 1.0;
    float frequency = noiseFrequency;

    // Loop bound must stay a constant expression in GLSL (matches maxOctaves).
    for (int i = 0; i < 4; i++) {
        float octaveMask = step(float(i), octaveCount - 1.0);
        n += octaveMask * amplitude * noise(uv * frequency);
        amplitude *= persistence;
        frequency *= lacunarity;
    }

    modifiedPosition.z -= n * terrainHeight;

    vec4 worldPos = world * vec4(modifiedPosition, 1.0);

    vPosition = worldPos.xyz;
    vNormal = normalize(mat3(world) * normal);
    v_uv = uv;

    gl_Position = worldViewProjection * vec4(modifiedPosition, 1.0);
}
