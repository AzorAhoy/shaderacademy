#version 300 es
precision highp float;

in vec3 vNormal;
in vec3 vPosition;
in vec2 v_uv;

uniform vec3 lightPosition;
uniform vec3 lightColor;
uniform vec3 objectColor;
uniform float shininess;
uniform sampler2D u_texture;
uniform float u_time;
uniform float u_maxTime;

out vec4 fragColor;

void main() {
    // Sample the texture
    vec4 texColor = texture(u_texture, v_uv);
    
    // Calculate transparency based on Y position (lower Y = more transparent) - faster change
    float yPosition = vPosition.y;
    float maxY = 5.0; // Maximum Y position (top)
    float minY = -5.0; // Minimum Y position (bottom) - smaller range for faster change
    
    // Calculate fade factor based on Y position - faster transition
    float fadeFactor = 1.0;
    if (yPosition < maxY) {
        float fadeRange = maxY - minY;
        float fadeProgress = (maxY - yPosition) / fadeRange;
        // Make the fade change faster by using a power function
        fadeFactor = 1.0 - pow(fadeProgress, 0.5); // Faster fade (0.5 power makes it change faster)
        fadeFactor = clamp(fadeFactor, 0.0, 1.0);
    }
    
    // Apply the fade factor to the texture's alpha
    fragColor = vec4(texColor.rgb, texColor.a * fadeFactor);
}
