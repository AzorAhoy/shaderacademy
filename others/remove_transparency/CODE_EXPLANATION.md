# Remove Transparency: Compositing a Texture over White

This example uses a texture's alpha to blend its RGB color with white. The
current shader gets the intended RGB values for a straight-alpha texture, but
it does not always output an opaque pixel. That distinction matters if the
renderer uses the result's alpha for another blend.

## Vertex shader

The [vertex shader](./vert.glsl) uses GLSL ES 3.00 (WebGL 2). It assigns the
incoming `position` directly to `gl_Position`, so the host must supply
clip-space positions. It also copies the `uv` attribute to `v_uv`. The GPU
interpolates `v_uv` across each triangle so that each fragment gets its own
texture coordinate.

## Fragment shader

### 1. Sample the source texture

The [fragment shader](./frag.glsl) runs for each covered fragment. Its `v_uv`
input tells `texture` where to sample, and the sampler uniform `u_texture`
selects the texture unit that the host must bind the source image to:

```glsl
vec4 c = texture(u_texture, v_uv);
```

The sample `c` has four channels: `c.rgb` is its color and `c.a` is its opacity.
An alpha of `0.0` means none of the source color should contribute; `1.0` means
all of it should. This walkthrough assumes straight alpha: the texture's RGB
values have not already been multiplied by alpha.

### 2. Pick the color: how much red, how much white?

Say the texture sample is red with alpha `0.5`. The shader takes 50% of the
red and fills the other 50% with white. The result is pink:

```text
0.5 * (1, 0, 0) + 0.5 * (1, 1, 1) = (1, 0.5, 0.5)
```

The same rule works at the ends: alpha `0.0` gives all white, and alpha `1.0`
gives all red. In general, the source gets weight `c.a` and white gets
weight `1.0 - c.a`.

The shader writes this blend two ways: first as a weighted sum, then with
`mix(whiteColor, c, c.a)`. The second assignment replaces the first; it does
not blend the colors a second time.

### 3. Set the opacity: should anything show through the pink?

**No.** Once the red has been placed over solid white, the output should be
opaque. The source alpha decides *which shade of pink* to output, not whether
that pink should let another background show through.

The current code gives the right pink, but it mixes two `vec4` values, so it
blends the alpha channels just like the RGB channels. In the same example,
it takes half of white's alpha (`1.0`) and half of red's alpha (`0.5`):

```text
0.5 * 1.0 + 0.5 * 0.5 = 0.75
```

That's why the checkerboard still shows through the middle swatch below.
To keep the pink but make it opaque, replace both `fragColor` assignments with
a blend of just the RGB channels and write `1.0` for alpha:

```glsl
vec3 rgb = mix(whiteColor.rgb, c.rgb, c.a);
fragColor = vec4(rgb, 1.0);
```

## Visual example: a half-transparent red texel

![Three swatches on checkerboards: the red source at alpha 0.50, the shader's pink output at alpha 0.75, and the same pink at alpha 1.00. The checkerboard shows through the first two swatches only.](./alpha-compositing.svg)

The two outputs have the same RGB, `(1.0, 0.5, 0.5)`. The center swatch
changes appearance across the checkerboard because a later alpha blend lets
25% of that background show through. The right swatch stays pink on both
light and dark squares because its alpha is `1.0`. The checkerboard is only a
visual aid for that later blend; the shader itself always uses white.
