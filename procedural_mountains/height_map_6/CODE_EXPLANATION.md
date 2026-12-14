# Height Map 6: Two-Octave Procedural Terrain

This lesson adds a second, finer layer of [value noise](../../GLOSSARY.md)
to the mountain-height calculation. The [vertex shader](./vert.glsl) deforms
the mesh from UV coordinates, and the [fragment shader](./frag.glsl) applies
a simple Lambert diffuse light.

The shader does not read a texture or supply a mesh. The host is responsible
for the vertices, UV layout, matrices, camera, and light. With a flat,
subdivided local XY mesh and UVs spanning `[0, 1]`, the resulting height
field resembles a noisy terrain surface.

## A few words to know

- **Noise:** a deterministic pseudo-random field. The same UV coordinate
  always produces the same number.
- **Octave:** one noise layer. Higher-frequency octaves contain smaller
  details.
- **Frequency:** how quickly a pattern repeats in UV space.
- **Persistence:** how strongly a finer octave contributes relative to the
  first octave.
- **Lacunarity:** the frequency multiplier for the next octave.
- **Fractal sum:** a terrain height made by adding several weighted noise
  frequencies.

## The big idea

The vertex shader samples one low-frequency octave and one octave with twice
the frequency:

```glsl
float n = noise(uv * noiseFrequency);
n += persistence * noise(uv * noiseFrequency * lacunarity);
```

This produces a weighted height value `n`. The shader subtracts that value
from local Z:

```glsl
modifiedPosition.z -= n * terrainHeight;
```

The lesson's constants are:

| Parameter | Value | Effect |
| --- | --- | --- |
| `noiseFrequency` | `4.0` | Base noise repeats four times across UV space |
| `terrainHeight` | `2.5` | Converts noise into vertical displacement |
| `persistence` | `0.5` | Gives the second octave half the first octave's weight |
| `lacunarity` | `2.0` | Makes the second octave use twice the base frequency |

Each octave's raw value is in approximately `[0, 1]`. The first has weight
`1`; the second has weight `0.5`. Therefore `n` is in approximately
`[0, 1.5]`, and the negative Z displacement is in approximately
`[0, 3.75]` local units. This calculation is not normalized by
`1 + persistence`, so its range differs from an average of the two octaves.

```text
Base octave:     broad, smooth hills
                 ~ ~ ~ ~ ~

Fine octave:       small ridges and variation
                  ^^ ^ ^^

Combined result: broad hills + smaller detail
                 ~^~~^~~~
```

The figures are conceptual; the hash and UV values determine the exact shape.

## Understanding the octaves

An **octave** is an individually sampled noise layer with its own frequency
and weight. It is not a separate image or texture. The shader calls the same
`noise` function once for the broad layer and once for the fine layer.

The frequency controls how much distance along a noise grid produces one
variation:

```text
UV across one square

Base octave, frequency 4
+------+------+------+------+
| wide | wide | wide | wide |
+------+------+------+------+

Fine octave, frequency 8
+---+---+---+---+---+---+---+---+
|sml|sml|sml|sml|sml|sml|sml|sml|
+---+---+---+---+---+---+---+---+
```

One complete UV square contains four base-noise grid intervals but eight fine
noise intervals. Doubling the frequency therefore gives the fine octave twice
as many variations.

The two octaves can be visualized as heights along a line:

```text
Base octave (weight 1.0):
height
  |           *                 *
  |       *       *         *       *
  |   *               * *             *
  +------------------------------------> u

Fine octave (weight 0.5):
height
  |     *   * *   *     * *   *
  |  *   *     *   * *       *   *
  +------------------------------------> u

Combined result:
height
  |         *       *       *
  |      *     * * *   * *     *
  |   * *             *       * *
  +------------------------------------> u
```

The combined line keeps the broad shape of the base octave and adds smaller
bends from the fine octave.

### Frequency, lacunarity, and persistence

These two parameters control the relationship between the octaves:

```text
Base octave
frequency = 4
weight    = 1.0
        |
        | lacunarity = 2.0
        v
Fine octave
frequency = 4 * 2 = 8
weight    = 1.0 * 0.5 = 0.5
```

- **Lacunarity** changes the fine octave's frequency. A value of `2.0`
  doubles it; a value of `3.0` would make it `4 * 3 = 12`.
- **Persistence** changes the fine octave's weight. A value of `0.5` gives
  it half the contribution of the base octave. Higher persistence makes
  rough detail stronger.

More generally, each octave in a longer noise sequence can be described by:

```text
frequency = baseFrequency * lacunarity^octaveIndex
weight    = persistence^octaveIndex
```

Here the base octave has index `0`, the fine octave has index `1`, and
`lacunarity^1 = 2.0` and `persistence^1 = 0.5`.

The important relationship is that each octave is a different copy of the
noise pattern:

```glsl
noise(uv * 4.0);         // broad octave
noise(uv * 8.0);         // fine octave, twice the frequency
```

They also use the same UV-to-grid rule and the same hash function. They
produce different values because they sample different points in the same
kind of noise grid.

The following table compares the result in words:

| Setting change | Effect on the terrain |
| --- | --- |
| Lower lacunarity | The fine octave becomes less dense; detail changes more slowly |
| Higher lacunarity | The fine octave becomes denser; detail becomes smaller |
| Lower persistence | Broad hills dominate and fine roughness fades |
| Higher persistence | Fine ridges and bumps contribute more strongly |
| `persistence = 0.0` | The second octave contributes nothing |
| `lacunarity = 1.0` | Both octaves sample the same frequency, though they may differ by position |

## How the pipeline works

1. The host provides each mesh vertex's local position, normal, and UV.
2. The vertex shader creates deterministic hash values at the four integer
   grid corners surrounding a UV point.
3. Smooth interpolation blends those corner values into one noise value.
4. The shader repeats that process at twice the frequency.
5. It combines the two values and displaces local Z.
6. It transforms the displaced position to world and clip space.
7. Rasterization interpolates the modified position and normal.
8. The fragment shader uses those values to calculate Lambert diffuse light.

## Vertex shader, step by step

### 1. Declare inputs and outputs

```glsl
in vec3 position;
in vec3 normal;
in vec2 uv;

uniform mat4 world;
uniform mat4 worldView;
uniform mat4 worldViewProjection;

out vec3 vNormal;
out vec3 vPosition;
out vec2 v_uv;
```

`position`, `normal`, and `uv` come from the mesh. `world` places the modified
position in world space, and `worldViewProjection` places it in clip space.
`worldView` is declared but unused.

The outputs go to the fragment shader:

- `vPosition` is the displaced vertex in world space.
- `vNormal` contains the original normal transformed by `world`.
- `v_uv` passes the original UV through.

The fragment shader does not use `v_uv`, although this declaration preserves
it for other shaders or a future terrain color map.

### 2. Hash the integer grid point

```glsl
float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}
```

`noise` calls `hash` with integer lattice coordinates. The hash creates a
deterministic value in approximately `[0, 1]` for each coordinate pair.
No time or random seed is involved, so a given UV and frequency always
sample the same result.

`fract` keeps the fractional part of a number, so it helps map the intermediate
values into a repeatable range. This function is pseudo-random: nearby
coordinates are not guaranteed to look similar. The smooth interpolation
inside `noise` creates continuity between neighboring grid points.

### 3. Find the noise grid cell

```glsl
vec2 i = floor(p);
vec2 f = fract(p);
```

For a noise coordinate `p`, `i` is the lower-left integer grid point and `f`
is the position inside that grid cell. For example:

| `p` | `i` (cell origin) | `f` (fraction inside cell) |
| --- | --- | --- |
| `(2.2, 4.8)` | `(2, 4)` | `(0.2, 0.8)` |
| `(3.0, 4.0)` | `(3, 4)` | `(0, 0)` |
| `(3.9, 5.1)` | `(3, 5)` | `(0.9, 0.1)` |

### 4. Smooth the interpolation weight

```glsl
vec2 u = f * f * (3.0 - 2.0 * f);
```

This is a component-wise smoothstep curve. It is `0` at `f = 0`, `1` at
`f = 1`, and `0.5` at `f = 0.5`. Compared with direct linear interpolation,
it makes motion across grid boundaries smooth at both edges.

The result is not a height by itself. It controls how much of the four
neighboring corner values contribute.

### 5. Read four corners and blend them

```glsl
float a = hash(i);
float b = hash(i + vec2(1.0, 0.0));
float c = hash(i + vec2(0.0, 1.0));
float d = hash(i + vec2(1.0, 1.0));

return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
```

The corner labels are:

```text
c = upper-left       d = upper-right


a = lower-left       b = lower-right
```

The first two `mix` calls blend horizontally:

- `mix(a, b, u.x)` across the lower edge.
- `mix(c, d, u.x)` across the upper edge.

The final `mix(..., u.y)` blends vertically between those results.
The overall result is one smooth value for the sampled UV position.

### 6. Choose the base and fine frequencies

```glsl
float noiseFrequency = 4.0;
float terrainHeight = 2.5;
float persistence = 0.5;
float lacunarity = 2.0;
```

The base noise is sampled at `uv * 4.0`. The UV coordinates are therefore
used as a coordinate space for the procedural pattern; they do not become
world coordinates directly.

The fine octave is sampled at:

```glsl
uv * noiseFrequency * lacunarity
```

With the lesson's values, this is `uv * 8.0`. It has two grid cells of
variation for every one cell in the base octave. This spacing follows UV
space rather than guaranteeing a particular world-space scale: the host's
mesh scale and UV layout determine the rendered size.

### 7. Add the two octaves

```glsl
float n = noise(uv * noiseFrequency);
n += persistence * noise(uv * noiseFrequency * lacunarity);
```

For example, suppose the base octave returns `0.8` and the fine octave
returns `0.4`.

```text
base:       1.0 * 0.8 = 0.8
fine:       0.5 * 0.4 = 0.2
combined n:             1.0
```

The first octave contributes `80%` of this combined result. The second
octave adds small, higher-frequency variation.

In actual noise, both samples vary independently according to their UV
positions. Increasing `persistence` makes the fine octave more influential;
decreasing it makes the terrain smoother. Increasing `lacunarity` makes
the fine octave repeat over a denser grid.

The implementation has only two fixed octaves. It does not loop over a
requested octave count. It is a compact fractal-noise-like construction,
not the complete set of octaves used by every noise implementation.

### 8. Displace local Z

```glsl
vec3 modifiedPosition = position;
modifiedPosition.z -= n * terrainHeight;
```

The shader copies the vertex position and changes only Z. It leaves X and Y
unchanged. `n = 0` leaves Z unchanged. `n = 1` moves Z down `2.5` local
units; `n = 1.5` moves it down `3.75` units:

| Base value | Fine value | `n` | Z displacement |
| --- | --- | --- | --- |
| `0.2` | `0.8` | `0.6` | `-1.5` |
| `0.8` | `0.4` | `1.0` | `-2.5` |
| `1.0` | `1.0` | `1.5` | `-3.75` |

Negative local Z is only the lesson's displacement direction. It is not
automatically world-space down or up. The world transform determines the
final orientation.

### 9. Transform the displaced position and normal

```glsl
vec4 worldPos = world * vec4(modifiedPosition, 1.0);

vPosition = worldPos.xyz;
vNormal = normalize(mat3(world) * normal);
v_uv = uv;

gl_Position = worldViewProjection * vec4(modifiedPosition, 1.0);
```

`worldPos` is the displaced vertex in world space. `vPosition` forwards it
to the fragment shader for the vector toward the light.

`mat3(world)` extracts the linear part of the world transform and leaves out
translation. `normalize` removes scale from the transformed normal:

```text
local normal -> linear world transform -> normalized world normal
```

This code is a limit, not a normal recalculation: it transforms the original
mesh normal instead of the normal of the displaced terrain. The limitation
is especially visible on a deformed flat plane.

`gl_Position` sends the same displaced local position through
`worldViewProjection` for clipping and rasterization. The expected host
matrix convention is usually:

```glsl
worldViewProjection = projection * view * world;
```

The transformation logic assumes column-vector matrix multiplication matching
the renderer conventions.

## Fragment shader, step by step

### 1. Receive the values

```glsl
in vec3 vNormal;
in vec3 vPosition;
in vec2 v_uv;

uniform vec3 lightPosition;
uniform vec3 lightColor;
uniform vec3 objectColor;

out vec4 fragColor;
```

Rasterization interpolates `vNormal` and `vPosition` across each triangle.
`lightPosition` must be in world space to match `vPosition`.
`v_uv` and its interpolation are unused. The fragment shader outputs
`fragColor`.

### 2. Normalize the surface and light directions

```glsl
vec3 normal = normalize(vNormal);
vec3 lightDir = normalize(lightPosition - vPosition);
```

Interpolation can change a normal's length, so `normalize` gives it unit
length again. `lightPosition - vPosition` points from the visible surface
toward the light; `normalize` turns that difference into a direction.

A surface normal or light vector of length zero cannot be normalized reliably.

### 3. Calculate Lambert diffuse lighting

```glsl
float diff = max(dot(normal, lightDir), 0.0);
vec3 diffuse = diff * lightColor;
```

The dot product measures alignment:

- `1` means the normal and light direction point the same way.
- `0` means they are perpendicular.
- Negative values mean the normal faces away from the light.

`max` prevents negative diffuse contributions. The light's RGB color is
multiplied by this brightness.

### 4. Apply object color

```glsl
vec3 result = diffuse * objectColor;
fragColor = vec4(result, 1.0);
```

RGB components are multiplied component-by-component. For example:

```text
diff = 0.8
lightColor = (1.0, 1.0, 1.0)
objectColor = (0.4, 0.6, 0.2)

result = (0.32, 0.48, 0.16)
```

The output alpha is `1.0`. This shader includes no ambient term, specular
highlight, shadow, or distance attenuation.

## Important limitations

### Height is evaluated at vertices

The GPU does not execute noise at every visible fragment. It executes this
vertex shader once per vertex, moves those vertices, and then draws straight
triangles between them.

A coarse or poorly subdivided mesh can therefore hide small noise features.
For a flat XY plane, a denser grid gives the height field more vertices and
allows the noise to form finer terrain slopes. More vertices can reveal the
pattern, but noise is not automatically evaluated inside every triangle.

UV seams, UV wrapping, repeated vertices, existing Z coordinates, and
non-uniform UV-to-position mappings can also change the final shape.

### Vertex normals are not recomputed

The shader passes the original normal, transformed by the world matrix. It
does not compute the gradient of `n` or construct a normal perpendicular to
the displaced surface.

For accurate terrain lighting:

1. Displace the mesh positions.
2. Recompute normals from neighboring displaced positions or from noise
   derivatives.
3. Transform the resulting normals with the inverse transpose of the world
   matrix's linear part when the host uses non-uniform scaling or shearing.

The current Lambert calculation can still demonstrate broad lighting
changes, but it may not correctly describe the steep hills and valleys.

## Experiments

1. Set `persistence` to `0.0` to remove the fine octave.
2. Set `persistence` to `0.5`, `0.75`, or `1.0` to compare detail strength.
3. Set `lacunarity` to `2.0`, `3.0`, or `4.0` to compare octave spacing.
4. Set `terrainHeight` to `1.0`, `2.5`, or `5.0` to compare terrain height.
5. Increase mesh density while keeping the UV range fixed to see where noise
   detail becomes visible.
6. Move `lightPosition` and compare the result with the original normal
   limitation.

Open the [octave terrain explorer](./octave-demo.html) to adjust frequency,
persistence, lacunarity, and terrain height, then compare the three height
layers at a selected UV coordinate.
