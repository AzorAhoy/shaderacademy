#version 300 es
precision highp float;

in vec3 vPosition;

uniform vec3 lightPosition;
uniform vec3 lightColor;
uniform sampler2D u_texture;

out vec4 fragColor;

void main() {
    // Rebuild the normal of the displaced terrain from screen-space derivatives
    vec3 normal = normalize(cross(dFdx(vPosition), dFdy(vPosition)));
    if (normal.y < 0.0) {
        normal = -normal;
    }

    // How many times the texture repeats per world unit
    float textureScale = 0.5;
    vec3 p = vPosition * textureScale;

    // Projecting from above only. The texture stretches on steep slopes.
    vec3 colorY = texture(u_texture, p.xz).rgb;

    // TODO 1: Also project along the other two axes, using p.zy and p.xy
    vec3 colorX = texture(u_texture, p.zy).rgb;
    vec3 colorZ = texture(u_texture, p.xy).rgb;

    // TODO 2: Compute the blend weights: abs(normal) raised to the power of sharpness
    float sharpness = 8.0;
    vec3 weights = pow(abs(normal), vec3(sharpness));

    // TODO 3: Divide the weights by their sum, so they add up to 1
    weights /= weights.x + weights.y + weights.z;
    // TODO 4: Combine the three colors using the weights
    vec3 albedo = colorX * weights.x + colorY * weights.y+ colorZ * weights.z;

    float diff = max(dot(normal, normalize(lightPosition - vPosition)), 0.0);
    vec3 lighting = (0.35 + diff) * lightColor;
    fragColor = vec4(albedo * lighting, 1.0);
}
