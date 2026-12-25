# Code Snippets: Quick Reference

Short, reusable GLSL patterns and links to the repository's focused
walkthroughs. Snippets are examples, not complete renderer setups: the host
application supplies shader inputs, uniforms, textures, and framebuffer
configuration.

For terminology, see the [glossary](./GLOSSARY.md). For axes, UVs, and texture
coordinates, see [coordinate conventions](./COORDINATE_CONVENTIONS.md).

## Common GLSL operations

These are GLSL shader functions, not CPU-side OpenGL/WebGL API calls.

| Operation | Pattern | Typical use |
| --- | --- | --- |
| `mix(a, b, t)` | `mix(colorA, colorB, amount)` | Interpolate values. `t` is not clamped; out-of-range values extrapolate. |
| `smoothstep(a, b, x)` | `smoothstep(edge0, edge1, value)` | Smooth transition from 0 to 1. Requires `edge0 < edge1`. |
| `step(edge, x)` | `step(threshold, value)` | Hard threshold: 0 below the edge, 1 at or above it. |
| `clamp(x, lo, hi)` | `clamp(roughness, 0.04, 1.0)` | Limit a value to a range. |
| `dot(a, b)` | `max(dot(normal, lightDir), 0.0)` | Compare directions; with normalized vectors, gives their angle cosine. |
| `cross(a, b)` | `normalize(cross(tangentX, tangentY))` | Find a vector perpendicular to two non-parallel 3D vectors, such as a surface normal. |
| `normalize(v)` | `normalize(surfaceNormal)` | Convert a nonzero vector to unit length. Avoid normalizing zero vectors. |
| `fract(x)` | `fract(uv * repeats)` | Keep the fractional part for repeating procedural patterns. |
| `sin(x)` | `sin(distance * frequency - time * speed)` | Periodic motion and patterns; input is in radians. For a height profile, `sin(x)` varies height with X. |
| `inverse(M)` | `inverse(mat3(world))` | Invert a nonsingular square matrix. |
| `transpose(M)` | `transpose(inverse(mat3(world)))` | Swap rows and columns; combined with `inverse` for a normal matrix under non-uniform transforms. |
| `texture(s, uv)` | `texture(u_texture, v_uv)` | Sample a texture using its configured filtering and wrapping. |

For explicit mip selection, use `textureLod(sampler, uv, lod)`. For a
displaced lookup whose derivatives are unstable, `textureGrad` accepts explicit
UV gradients. `dFdx`, `dFdy`, and `fwidth` measure screen-space variation and
are fragment-shader operations.

A central finite difference estimates a derivative from nearby samples:

```glsl
float derivative = (f(x + d) - f(x - d)) / (2.0 * d);
```

Choose a nonzero `d` appropriate to the coordinate scale. For a height surface,
the derivative tells how the height changes along an axis and can be used to
build tangent vectors before taking their cross product. See the
[sinusoidal height-surface example](./others/vertex_position_3/CODE_EXPLANATION.md)
for a finite-difference calculation and a normal-basis caveat.

## Instanced vertex transformation

Pack each instance's `mat4` into four per-instance `vec4` attributes. This
pattern is used in
[`procedural_mesh_7/vert.glsl`](./procedural_mesh_basics/procedural_mesh_7/vert.glsl):

```glsl
in vec4 world0;
in vec4 world1;
in vec4 world2;
in vec4 world3;

uniform mat4 view;
uniform mat4 projection;

void main() {
    mat4 instanceWorld = mat4(world0, world1, world2, world3);
    vec4 worldPos = instanceWorld * vec4(position, 1.0);
    gl_Position = projection * view * worldPos;
}
```

Configure the renderer so the four matrix attributes advance once per
instance, and bind their columns in a consistent order. Provide matching
`view` and `projection` matrices.

## Sample a 2D texture

Pass mesh UVs from the vertex shader to the fragment shader, then sample the
interpolated coordinates:

```glsl
in vec2 v_uv;
uniform sampler2D u_texture;
out vec4 fragColor;

void main() {
    fragColor = texture(u_texture, v_uv);
}
```

The host binds the texture and assigns its texture unit to `u_texture`.
Filtering, wrapping, mipmaps, and image orientation are also configured by the
host.

## Red-channel threshold transition

Hide pixels as the threshold increases. The sampled texture's red channel
provides the mask:

```glsl
vec4 color = texture(u_texture, v_uv);
float progress = u_time / u_maxTime;
float mask = step(progress, color.r);
color.a *= mask;
fragColor = color;
```

Use a positive, nonzero `u_maxTime` and clamp `progress` if it must remain in
`[0, 1]`. Pixels with red below the threshold become transparent; RGB is
unchanged. The host must enable appropriate blending for transparent pixels to
reveal what is behind them.

## Focused walkthroughs

Use these guides for the longer implementations and their assumptions:

- [Transformations, rotations, taper, twist, and scale](./transforms/README.md)
- [G-buffer, MRT, depth, normals, and deferred lighting](./g_buffer/README.md)
- [Reflection and Fresnel](./materials/light_6/SimpleReflection_Explanation.md)
- [Cook-Torrance PBR and tone mapping](./materials/light_7/PBR_Explanation.md)
- [Parallax Occlusion Mapping](./materials/parallax_2/POM_Explanation.md)
- [Mouse-centered ripple](./interactive/interact_5/CODE_EXPLANATION.md)
- [Animated scanlines](./uv/uv_4/CODE_EXPLANATION.md)
- [Particle targets and animation](./particles/particle_2/CODE_EXPLANATION.md)
- [Procedural mesh and indexed geometry](./procedural_mesh_basics/procedural_mesh_7/CODE_EXPLANATION.md)
- [Lathe surface and profile normals](./procedural_mesh_basics/lathe_1/CODE_EXPLANATION.md)
- [RGB/HSV conversion and hue animation](./color/color_1/CODE_EXPLANATION.md)
