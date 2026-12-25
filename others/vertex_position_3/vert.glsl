#version 300 es
precision highp float;

in vec3 position;
in vec3 normal;
in vec2 uv;

uniform mat4 world;
uniform mat4 worldView;
uniform mat4 worldViewProjection;

out vec3 vNormal;
out vec3 vPosition;
out vec2 v_uv;

// Height function now displaces in Z
float getHeight(float x, float y) {
    //TODO - modify this value:
    return sin(x);
}

void main()
{
    // Z is now vertical
    vec3 modifiedPosition = position;
    modifiedPosition.z = getHeight(modifiedPosition.x, modifiedPosition.y);

    // Normal approximation with respect to X and Y
    float d = 0.01;

    float dy_dx = (getHeight(position.x + d, position.y) - getHeight(position.x - d, position.y)) / (2.0 * d);

    vec3 tangentX = normalize(vec3(1.0, dy_dx, 0.0));
    vec3 tangentZ = normalize(vec3(0.0, 0.0, 1.0));
    vec3 newNormal = normalize(cross(tangentX, tangentZ));

    vNormal = mat3(transpose(inverse(world))) * newNormal;
    vPosition = vec3(world * vec4(modifiedPosition, 1.0));
    v_uv = uv;

    gl_Position = worldViewProjection * vec4(modifiedPosition, 1.0);
}
