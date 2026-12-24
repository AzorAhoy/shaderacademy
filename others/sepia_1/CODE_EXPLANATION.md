# Sepia 1: A Classic Sepia Filter

This shader gives an image a warm brown cast by rebuilding its red, green,
and blue channels from weighted sums. It leaves transparency unchanged.
Unlike [Sepia 2](../sepia_2/CODE_EXPLANATION.md), this lesson applies a direct
RGB conversion rather than adjusting contrast and brightness in stages.

## 1. Pass the position and texture coordinate

The [vertex shader](./vert.glsl) copies `position` to `gl_Position` without
applying a transform. The host application must supply vertex positions
already in clip space. The shader also copies `uv` to `v_uv`; the GPU
interpolates that coordinate across the triangle so each fragment knows
where to sample the image.

## 2. Sample the source color

In the [fragment shader](./frag.glsl), `uniform sampler2D u_texture` names
the source texture bound by the host. `texture(u_texture, v_uv)` reads its
RGBA color at the current texture coordinate. `R`, `G`, and `B` hold copies
of the sampled red, green, and blue values, and `vec4 sepia = color` starts
the result as a copy of the entire color, including alpha.

## 3. Rebuild the RGB channels

```glsl
sepia.r = 0.393*R + 0.769*G + 0.189*B;
sepia.g = 0.349*R + 0.686*G + 0.168*B;
sepia.b = 0.272*R + 0.534*G + 0.131*B;
```

Each output channel uses all three **original** channels. Green contributes
the most in each row. For any nonblack input with nonnegative RGB values,
the red output is higher than green, and green is higher than blue. That
ordering gives the warm cast. For example, neutral gray `(0.5, 0.5, 0.5)`
becomes approximately `(0.676, 0.602, 0.469)`.

The conversion is already implemented despite the `TODO` comment. There is
no explicit clamp in the shader: white `(1, 1, 1)` produces
`(1.351, 1.203, 0.937)` before any render-target conversion. A normalized
fixed-point target clamps components above `1`.

## 4. Write the result

`fragColor = sepia` sends the filtered color to the render target. Only RGB
was overwritten, so `sepia.a` still contains the sampled alpha.
