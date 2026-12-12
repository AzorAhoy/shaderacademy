#version 300 es
precision mediump float;

in vec2 v_uv;
out vec4 fragColor;

// Hash function for pseudo-random values
float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

// Simple value noise function
float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    
    // Smoothstep for smoother interpolation
    vec2 u = f * f * (3.0 - 2.0 * f);
    
    // Mix the four corners
    float a = hash(i);
    float b = hash(i + vec2(1.0, 0.0));
    float c = hash(i + vec2(0.0, 1.0));
    float d = hash(i + vec2(1.0, 1.0));
    
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

// Fractal Brownian Motion for more natural looking noise
float fbm(vec2 p) {
    float value = 0.0;
    float amplitude = 0.5;
    float frequency = 3.0;
    
    // Add several octaves of noise
    for (int i = 0; i < 5; i++) {
        value += amplitude * noise(p * frequency);
        amplitude *= 0.5;
        frequency *= 2.0;
    }
    
    return value;
}

void main() {
    // UV coordinates:
    vec2 uv = v_uv;
    
    // Generate noise
    float noise = fbm(uv * 5.0);
    
    // TODO: apply calculated noise into  Output the noise as grayscale
    fragColor = vec4(vec3(noise), 1.0);
}