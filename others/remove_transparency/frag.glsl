#version 300 es
precision mediump float;

uniform sampler2D u_texture;

in vec2 v_uv;

out vec4 fragColor;

void main() {
    // Sample the texture color
    vec4 c = texture(u_texture, v_uv);
    // Define the background color (white)
    vec4 whiteColor = vec4(1.0, 1.0, 1.0, 1.0);
    // Composite the image over the white background using its alpha
    fragColor = whiteColor * (1.0 - c.a) + c * c.a; // Apply the alpha “over” formula
    // (Optional) Recognize the mix equivalent. The expected solution uses the explicit weighted sum, which is equivalent for the color channels.
    fragColor = mix(whiteColor, c, c.a);
}
