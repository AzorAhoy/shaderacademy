# Blend 1: Textured Mask Transition

This example blends two textures using the red channel of a third mask texture.
The [vertex shader](./vert.glsl) forwards already-formed screen positions and
UV coordinates, while the [fragment shader](./frag.glsl) samples all three
textures and writes the mixed result.

The repository supplies the GLSL code, but not the host renderer or asset
loading. The application must bind the two images and mask to `u_texture1`,
`u_texture2`, and `u_mask`, respectively.

## What the pipeline does

1. The application provides four-component clip-space vertex positions and
   two-component UV coordinates.
2. The vertex shader passes the position and UV values into the rasterization
   pipeline.
3. The GPU interpolates `v_uv` across each triangle.
4. The fragment shader reads the mask and both textures at that UV.
5. The shader chooses a color along the straight RGBA blend from texture 2 to
   texture 1 using the mask's red channel.

## Vertex shader

### 1. Select GLSL ES 3.00

```glsl
#version 300 es
```

This selects the GLSL ES language used by WebGL 2.

### 2. Declare the vertex attributes

```glsl
in vec4 position;
in vec2 uv;
```

`position` is already in the four-component homogeneous position space expected
by `gl_Position`. `uv` contains the `(u, v)` texture coordinate associated with
the vertex.

### 3. Forward values to the fragment shader

```glsl
out vec2 v_uv;

void main() {
    gl_Position = position;
    v_uv = uv;
}
```

`gl_Position` is the required clip-space position output. This shader does not
apply a model, view, or projection matrix, so the host must prepare `position`
accordingly.

`v_uv` passes the UV unchanged. During rasterization, the GPU interpolates it
for each fragment. The fragment shader therefore receives the corresponding
sample location for a point on the rendered surface.

## Fragment shader

### 1. Declare precision and texture inputs

```glsl
#version 300 es
precision mediump float;

uniform sampler2D u_texture1;
uniform sampler2D u_texture2;
uniform sampler2D u_mask;
```

`mediump float` requests medium floating-point precision. The available
precision is device-dependent, but this shader only performs ordinary texture
sampling and a linear blend.

`sampler2D` is a texture object plus its sampling configuration. The host must
bind each sampler uniform to a texture unit. The two sampled colors and the
mask need not use the same image, but they are looked up with the same `v_uv`.

### 2. Receive the UV and declare the color output

```glsl
in vec2 v_uv;
out vec4 fragColor;
```

The incoming UV matches `v_uv` in the vertex shader. `fragColor` is the shader's
final RGBA color.

### 3. Read the mask's red channel

```glsl
float m = texture(u_mask, v_uv).r;
```

`texture` samples a 2D texture at `v_uv`. `.r` takes the first channel of the
result, converting the mask sample to a scalar between the values represented
by the texture:

- `0.0` selects the second texture in the blend expression.
- `1.0` selects the first texture.
- Intermediate values create a partial blend.

The mask source often uses a grayscale image. This works because grayscale
colors normally place the same value in R, G, and B, and only `.r` is needed
here. The mask's other channels do not affect the output.

### 4. Sample the two source textures

```glsl
vec4 a = texture(u_texture1, v_uv);
vec4 b = texture(u_texture2, v_uv);
```

`a` is texture 1, and `b` is texture 2. Because both textures are sampled with
the same UV, corresponding points in the two images align at a fragment.

### 5. Blend the textures

```glsl
fragColor = mix(b, a, m);
```

GLSL's `mix(a, b, t)` is the linear interpolation:

```text
mix(a, b, t) = a * (1 - t) + b * t
```

This shader reverses the blend argument order deliberately:

```text
mix(b, a, m) = b * (1 - m) + a * m
```

Therefore:

| Mask `m` | Result |
| --- | --- |
| `0.0` | entirely `b` / texture 2 |
| `0.25` | 25% texture 1 and 75% texture 2 |
| `0.5` | equal blend |
| `0.75` | 75% texture 1 and 25% texture 2 |
| `1.0` | entirely `a` / texture 1 |

The blend is applied to red, green, blue, and alpha because `a` and `b` are
`vec4` values. The mask controls the interpolation, not the alpha
of one specific texture or of the mask itself.

For example:

```glsl
a = vec4(1.0, 0.0, 0.0, 1.0); // red
b = vec4(0.0, 0.0, 1.0, 1.0); // blue
m = 0.25;
```

produces `0.25 * red + 0.75 * blue`, which is
`vec4(0.25, 0.0, 0.75, 1.0)`.

## Using the mask

A useful mask for this effect is a texture whose red channel is a spatial
pattern that changes between `0` and `1`, such as a gradient or thresholded
noise texture. As the pattern moves or its values are animated, the visible
region switches between texture 2 and texture 1.

The example itself does not animate or generate a mask. It requires the host
to supply an appropriate mask texture and can animate the transition by:

- replacing the mask texture,
- offsetting a mask's UV, or
- supplying a CPU-calculated mask texture or texture transform.

UV coordinates for all three textures are the same in this lesson. A host that
uses different image orientations or texture coordinate conventions must
prepare or upload the assets consistently. See
[UV coordinate conventions](../../COORDINATE_CONVENTIONS.md) for the
repository's general UV guidance.

## Rendering requirements and assumptions

- The host must provide a full-screen or otherwise UV-mapped quad using the
  `position` and `uv` attribute names.
- `position` must already be in the coordinate space for `gl_Position`.
- `u_texture1`, `u_texture2`, and `u_mask` must be bound to valid textures.
- Sampler wrapping and filtering are renderer/texture settings, not defined by
  this shader.
- The mask result is used directly as `m`. `mix` does not clamp the mask for
  this shader, and normalizing it depends on the texture's format and sampling
  configuration.
- The fragment output is opaque only if the sampled RGBA values are opaque
  (or if both source alphas produce an opaque result). It is not forced to
  `1.0`.

## What to look for

- A black mask selects texture 2; a white mask selects texture 1.
- A sharp binary mask creates a hard transition.
- A smooth gradient mask creates a spatially smooth blend.
- Swapping `u_texture1` and `u_texture2` reverses which image corresponds to
  mask values `0` and `1`.
- Different UV or image orientation settings can appear as misalignment, even
  though the shader code itself is internally consistent.
