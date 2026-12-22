# Blur 1: Box Blur

This example softens a texture by replacing each output fragment's color with
the average of a square neighborhood around its texture coordinate. Every sample
has the same weight, which is what makes this a **box blur**.

Open the [interactive blur demo](./blur-demo.html) in a browser to compare the
original and blurred textures. Radius 12 matches the shader's sample window;
radius 0 leaves the image unchanged. Switch the edge mode to see how texture
wrapping affects the blur at the borders.

## Vertex shader

The [vertex shader](./vert.glsl) copies `position` into `gl_Position` without
applying any transforms, so the input positions must already be in clip space.
It also passes `uv` to `v_uv`. The GPU interpolates `v_uv` across each triangle
so the fragment shader knows where to sample the texture.

## Fragment shader

The [fragment shader](./frag.glsl) reads `u_texture` and uses `u_resolution` to
convert sample offsets into UV offsets.

### 1. Calculate one texel's width and height in UV space

```glsl
vec2 pixel = 1.0 / u_resolution;
```

UV coordinates span `0` to `1` across the texture. If the host supplies the
source texture's width and height as `u_resolution`, `pixel` is the UV distance
of one texel along each axis. For a 512-by-256 texture, the step is `1/512`
horizontally and `1/256` vertically. If the host supplies the output size
instead and it differs from the source size, the offsets will not match
individual source texels.

### 2. Sample the square neighborhood

```glsl
vec2 samplePoint = v_uv + vec2(x, y) * pixel;
color += texture(u_texture, samplePoint);
total += 1.0;
```

Both loops run from `-12` through `+12`, including zero. That gives
`2 * 12 + 1 = 25` positions per axis, for **625 texture lookups per fragment**.
The `(0, 0)` offset samples the original UV; the other offsets sample around
it. Near the texture edges, some offsets fall outside `[0, 1]`. The sampler's
wrap mode determines what happens there: clamp-to-edge uses edge texels, while
repeat wraps to the opposite side.

### 3. Average the samples

```glsl
color /= total;
fragColor = color;
```

Dividing the sum by the sample count gives each sample the same weight. All
four channels are averaged, including alpha, so a transparency edge can soften
along with the color. The `TODO` comments are stale: the shader already
accumulates and normalizes its samples.

## Performance

The shader does the whole blur in one pass, but the lookup count grows with the
area of the sample window. A box blur can also be split into a horizontal pass
and a vertical pass: for this radius, that takes 25 lookups in each pass
instead of 625 in one pass, at the cost of an intermediate texture.
