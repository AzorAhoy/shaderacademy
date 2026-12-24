# Sepia 2: A Warm Matte-Film Grade

This example combines compressed shadows, reduced contrast, a warm tint,
and slight desaturation. Unlike the weighted RGB conversion in
[Sepia 1](../sepia_1/CODE_EXPLANATION.md), it grades the image in several steps.

## 1. Pass the position and texture coordinate

The [vertex shader](./vert.glsl) copies `position` directly to `gl_Position`,
so the host application must provide clip-space positions. It also copies
`uv` to `v_uv`. The GPU interpolates that coordinate across the triangle
for the fragment shader's texture lookup.

## 2. Sample the texture and set the grading parameters

The [fragment shader](./frag.glsl) uses `texture(u_texture, v_uv)` to read the
original RGBA color. The grading constants set a black-point threshold of
`0.3`, contrast of `0.65`, brightness multiplier of `1.2`, and RGB tint
of `(1.08, 1.0, 0.95)`. It also declares `intensity = 1.0`, but does
not use it.

## 3. Grade the RGB color in order

| Line | What it does |
| --- | --- |
| `vec3 color = max(original.rgb - vec3(blackPoint), 0.0);` | Subtracts `0.3` from each channel and floors the result at zero. Values at or below `0.3` collapse to zero in this step; the shadow lift happens on the next line, not here. |
| `color = (color - 0.5) * contrast + 0.5;` | Moves every channel 35% of the way toward `0.5`, reducing contrast. A channel at zero rises to `0.175`, creating the matte shadow floor. |
| `color *= brightness;` | Multiplies every channel by `1.2`. The `0.175` shadow floor rises to `0.21` before tinting. |
| `color *= tint;` | Multiplies channels separately: red rises by 8%, green stays the same, and blue falls by 5%. This warms the image without replacing all its original color. |
| `float luminance = dot(color, vec3(0.299, 0.587, 0.114));` | Computes a weighted brightness estimate from the tinted RGB, with green contributing most. |
| `color = mix(color, vec3(luminance), 0.15);` | Keeps 85% of the tinted color and adds 15% of a gray built from the brightness estimate. This reduces saturation slightly. |

For example, source black `(0, 0, 0)` ends up near
`(0.225, 0.211, 0.201)`. The result is a warm dark gray instead of pure
black, which is the matte look.

## 4. Write the result

`fragColor = vec4(color, original.a)` writes the graded RGB and copies the
original alpha. The grading steps above are already implemented despite
their `TODO` comments. The blend-with-original `TODO`, however, is still
unimplemented: the shader writes the fully graded color, so changing
`intensity` currently has no effect. The existing `mix` only blends the
tinted color with gray, not with the original image.
