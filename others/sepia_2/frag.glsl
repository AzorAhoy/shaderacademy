#version 300 es
precision mediump float;

uniform sampler2D u_texture;

in vec2 v_uv;
out vec4 fragColor;

void main() {
    // Sample the original texture
    vec4 original = texture(u_texture, v_uv);
    
    // Intensity of the effect (0.0 - 1.0)
    float intensity = 1.0;
    
    // Matte film look parameters
    float contrast = 0.65; // Reduced contrast
    float brightness = 1.2; // Slightly increased brightness
    vec3 tint = vec3(1.08, 1.0, 0.95); // Subtle warm tint
    
    // Lifted blacks (reduces deep shadows)
    float blackPoint = 0.3;
    
    // TODO: Apply the lifted blacks
    vec3 color = max(original.rgb - vec3(blackPoint), 0.0);
    
    // TODO: Adjust contrast and brightness
    color = (color - 0.5) * contrast + 0.5;
    color *= brightness;
    // TODO: Apply subtle color grading
    color *= tint;
    // Add a slight desaturation
    float luminance = dot(color, vec3(0.299, 0.587, 0.114));
    color = mix(color, vec3(luminance), 0.15);
    
    // TODO: Blend with original based on intensity
    
    // Preserve alpha channel
    fragColor = vec4(color, original.a);
}