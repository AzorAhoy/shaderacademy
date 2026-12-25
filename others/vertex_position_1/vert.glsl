#version 300 es
precision highp float;

in vec3 position;
in vec3 normal;
in vec2 uv;

uniform mat4 world;
uniform mat4 worldViewProjection;

uniform float u_time;

out vec3 vNormal;
out vec3 vPosition;
out vec2 v_uv;

void main() {
    // Define wave parameters
    float waveAmplitude = 1.4;        // Controls the height of the wave
    float waveFrequency = 2.0;        // Controls how many waves appear (higher = more compressed waves)
    float waveSpeed = 2.0;            // Controls how fast the waves move over time
    
    // Create a copy of the position that we'll modify
    vec3 modifiedPosition = position;
    
    // Apply sine wave to the y-coordinate based on x position and time
    float yChange = waveAmplitude * sin(waveFrequency * position.x + waveSpeed * u_time);
    // Add a second wave using cosine with half amplitude and different speed for more complex movement
    yChange += waveAmplitude * 0.5 * cos(waveFrequency * position.z + waveSpeed * u_time * 0.7);

    //TODO: apply newly calculate change to .y coordinate to returned vertex position.
    modifiedPosition.y += yChange;

    // Transform the vertex position to world space
    vec4 worldPos = world * vec4(modifiedPosition, 1.0);

    // Pass vertex attributes to the fragment shader
    vPosition = worldPos.xyz;         // World position for lighting calculations
    vNormal = normalize(mat3(world) * normal);  // Transform normal to world space
    v_uv = uv;                         // Pass texture coordinates unchanged
    
    // Output the final clip space position
    gl_Position = worldViewProjection * vec4(modifiedPosition, 1.0);
}