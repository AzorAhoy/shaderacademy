# Step-by-Step Explanation of the Value-Noise Shader

This lesson uses a pass-through vertex shader, [`vert.glsl`](./vert.glsl), to
send texture coordinates to the fragment shader. The fragment shader,
[`frag.glsl`](./frag.glsl), builds smooth value noise from a hash function and
layers several noise scales into fractal Brownian motion (fBM). It displays the
result as an opaque grayscale image.

The shader code is included here, but the host renderer must provide the
geometry and bind the `position` and `uv` vertex attributes.

## 1. Vertex shader: forward the texture coordinates

### Step 1: Declare the shader version

```glsl
#version 300 es
```

This selects GLSL ES 3.00, used by WebGL 2. In this version, shader inputs
and outputs use `in` and `out`.

### Step 2: Declare the vertex inputs and fragment output

```glsl
in vec4 position;
in vec2 uv;
out vec2 v_uv;
```

- `position` is the vertex position supplied by the renderer.
- `uv` is that vertex's 2D texture coordinate.
- `v_uv` carries the UV coordinate to the fragment shader. The rasterizer
  interpolates it across each triangle.

The renderer must bind vertex data to the `position` and `uv` attributes.

### Step 3: Set the position and pass through the UV

```glsl
gl_Position = position;
v_uv = uv;
```

`gl_Position` is the position used for clipping and rasterization. Since this
shader does not transform it, the supplied position must already be in the
coordinate space expected by the renderer. The UV is passed unchanged for use
by the fragment shader.

## 2. Fragment shader: generate and display layered noise

### Step 1: Declare the version, precision, and interface

```glsl
#version 300 es
precision mediump float;

in vec2 v_uv;
out vec4 fragColor;
```

The fragment shader runs for each rasterized fragment. `v_uv` is its
interpolated texture coordinate, and `fragColor` is the RGBA color it writes.
`mediump` requests medium floating-point precision, which is generally
sufficient for this effect.

### Step 2: Hash a grid point into a pseudo-random value

```glsl
float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}
```

`hash` deterministically maps a 2D input to a value in the range `[0, 1)`.
Multiplication and `fract` scramble the input coordinates; the dot product
mixes their components before the final fractional part is returned. The
result looks random, but the same input always produces the same value.

### Step 3: Interpolate hashes to make smooth value noise

```glsl
vec2 i = floor(p);
vec2 f = fract(p);
vec2 u = f * f * (3.0 - 2.0 * f);
```

Inside `noise`, `i` identifies the integer grid cell containing `p`, while
`f` is the point's local position within that cell. The polynomial in `u`
smoothly eases the local coordinates from 0 to 1. This reduces abrupt changes
at cell boundaries.

The function hashes the cell's four corners and interpolates between them:

```glsl
float a = hash(i);
float b = hash(i + vec2(1.0, 0.0));
float c = hash(i + vec2(0.0, 1.0));
float d = hash(i + vec2(1.0, 1.0));

return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
```

The inner `mix` calls blend horizontally across the bottom and top edges of
the cell. The outer `mix` blends those results vertically. Because neighboring
cells use the same corner values along shared edges, the result forms a
continuous pattern rather than isolated random squares.

### Step 4: Add noise at several scales with fBM

```glsl
float value = 0.0;
float amplitude = 0.5;
float frequency = 3.0;

for (int i = 0; i < 5; i++) {
    value += amplitude * noise(p * frequency);
    amplitude *= 0.5;
    frequency *= 2.0;
}
```

Fractal Brownian motion (fBM) sums several layers, often called octaves, of
noise. Each iteration doubles the frequency, making the pattern finer, and
halves the amplitude, making that finer detail less prominent. The five
octaves start with amplitude `0.5` and frequency `3.0`. Their amplitudes sum
to `0.96875`, so the accumulated result is approximately within `[0, 0.96875]`
when each `noise` value is within `[0, 1)`.

### Step 5: Scale the UVs and calculate the fBM value

```glsl
vec2 uv = v_uv;
float noise = fbm(uv * 5.0);
```

The fragment's UV coordinate is multiplied by `5.0` before it is sent to
`fbm`. This scales up the input domain, making the noise vary more rapidly
across the rendered surface. The fBM function then adds its
five increasingly fine octaves.

### Step 6: Write the noise as grayscale

```glsl
fragColor = vec4(vec3(noise), 1.0);
```

Constructing `vec3(noise)` places the same value in the red, green, and blue
channels, producing grayscale: lower values are darker and higher values are
brighter. The alpha value is `1.0`, so the output is fully opaque.