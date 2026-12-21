# Height Map 8: Animated Multi-Octave Terrain

This lesson builds terrain by displacing mesh vertices with value noise, then
shades the result with diffuse and ambient lighting. The [vertex shader](./vert.glsl)
gradually adds up to four noise octaves over time. The [fragment shader](./frag.glsl)
reconstructs the displaced surface normal, lights the surface, and blends
between grass and dirt according to its slope.

The folder contains the shaders, not the renderer or mesh. The host application
must supply a sufficiently subdivided mesh with positions and UVs, the transform
matrices, a time value, and the light and color uniforms. The terrain detail is
limited by the mesh: a vertex shader moves vertices, and the rasterizer joins
those vertices with triangles.

## Key ideas

- **Value noise** assigns a deterministic pseudo-random value to each grid
  corner and smoothly interpolates between the corners.
- **An octave** is a noise layer at a particular frequency and amplitude.
- **Frequency** controls the size of the noise features: higher frequency
  creates finer detail.
- **Amplitude** controls how much a layer contributes to the terrain height.
- **A normal** points perpendicular to a surface and is used to calculate
  lighting and slope.

## How the shaders work together

1. The host sends each vertex's local position, normal, and UV to the vertex
   shader, along with transformation matrices and `u_time`.
2. The vertex shader samples up to four noise layers at the vertex's UV,
   with the number of active layers increasing as time passes.
3. It moves the vertex along local negative Z, transforms the moved position
   into world and clip space, and passes data to the fragment shader.
4. The rasterizer interpolates the varying values across each triangle.
5. The fragment shader estimates a normal from neighboring world-space
   positions, computes lighting and slope, and writes the final color.

## Vertex shader: animate and displace the terrain

### 1. Declare the shader version, precision, and inputs

```glsl
#version 300 es
precision highp float;

in vec3 position;
in vec3 normal;
in vec2 uv;
```

GLSL ES 3.00 is used by WebGL 2. `highp` requests high floating-point
precision, which helps keep the noise and geometry calculations stable.

- `position` is the input vertex position in the mesh's local coordinates.
- `normal` is the input vertex normal. This shader transforms and passes it
  along, although the fragment shader calculates a new normal from the
  displaced geometry instead.
- `uv` is the vertex's 2D coordinate on the mesh. It provides the input
  coordinates for the noise; it is independent of the vertex's 3D position.

### 2. Receive transforms and animation time

```glsl
uniform mat4 world;
uniform mat4 worldView;
uniform mat4 worldViewProjection;
uniform float u_time;
```

The host sets these uniforms:

- `world` transforms a point from local space to world space.
- `worldViewProjection` transforms a local point to clip space for
  rasterization. It normally combines world, view, and projection transforms.
- `u_time` controls how many noise octaves have been enabled.

`worldView` is declared but not used in this shader. It may be part of the
renderer interface or retained from a related shader; this code's position
outputs use `world` and `worldViewProjection`.

### 3. Declare values passed to the fragment shader

```glsl
out vec3 vNormal;
out vec3 vPosition;
out vec2 v_uv;
```

These are interpolated across each rendered triangle. `vPosition` provides a
world-space position for lighting and derivative-based normal reconstruction.
`vNormal` is a transformed vertex normal, but the current fragment shader does
not use it. `v_uv` is passed through but is also unused by the current fragment
shader.

### 4. Hash grid points into repeatable pseudo-random values

```glsl
float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}
```

`hash` maps a 2D grid coordinate to a deterministic value in `[0, 1)`. The
multiplication and fractional part scramble the coordinates; the dot product
mixes their components, and the final `fract` returns a value between zero
and one. It is pseudo-random rather than truly random: the same input always
produces the same result.

### 5. Interpolate four hashes to make smooth value noise

```glsl
vec2 i = floor(p);
vec2 f = fract(p);
vec2 u = f * f * (3.0 - 2.0 * f);
```

Inside `noise`, `i` is the integer coordinate of the grid cell containing
`p`, and `f` is the position within that cell. The polynomial produces a
smooth interpolation weight from each component of `f`, easing the transition
at the cell edges.

The function hashes the cell's four corners and interpolates horizontally,
then vertically:

```glsl
float a = hash(i);
float b = hash(i + vec2(1.0, 0.0));
float c = hash(i + vec2(0.0, 1.0));
float d = hash(i + vec2(1.0, 1.0));

return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
```

`mix(x, y, t)` blends from `x` to `y` by weight `t`. The shared corner
hashes ensure neighboring cells join continuously. This `noise` function is
one octave; the vertex shader calls it at different frequencies to build
the layered terrain.

### 6. Copy the position and set the terrain parameters

```glsl
vec3 modifiedPosition = position;

float noiseFrequency = 4.0;
float terrainHeight = 2.5;
float persistence = 0.5;
float lacunarity = 2.0;
float maxOctaves = 4.0;
float secondsPerOctave = 5.0;
```

The original position is copied so its local coordinates can be modified
without changing the input value. The parameters control the noise layers:

| Parameter | Value | Meaning |
| --- | ---: | --- |
| `noiseFrequency` | `4.0` | Starting frequency in UV space |
| `terrainHeight` | `2.5` | Scale applied to the combined noise height |
| `persistence` | `0.5` | Multiplier applied to each next octave's amplitude |
| `lacunarity` | `2.0` | Multiplier applied to each next octave's frequency |
| `maxOctaves` | `4.0` | Maximum active octave count |
| `secondsPerOctave` | `5.0` | Time interval between octave increases |

### 7. Increase the active octave count as time advances

```glsl
float octaveCount =
    min(floor(u_time / secondsPerOctave) + 1.0, maxOctaves);
```

Dividing time by five and taking `floor` counts completed five-second
intervals. Adding one starts with the first octave, and `min` caps the count
at four. For nonnegative time, the count is:

| `u_time` interval | Active octaves |
| --- | ---: |
| `0` to less than `5` seconds | 1 |
| `5` to less than `10` seconds | 2 |
| `10` to less than `15` seconds | 3 |
| `15` seconds and later | 4 |

The transition is stepped rather than continuous: a new octave becomes active
at each interval boundary. The expression does not clamp negative time to
zero, so the host is expected to provide a nonnegative `u_time`.

### 8. Sum the active noise octaves

```glsl
float n = 0.0;
float amplitude = 1.0;
float frequency = noiseFrequency;

for (int i = 0; i < 4; i++) {
    float octaveMask = step(float(i), octaveCount - 1.0);
    n += octaveMask * amplitude * noise(uv * frequency);
    amplitude *= persistence;
    frequency *= lacunarity;
}
```

The loop always has four iterations because GLSL requires a compile-time loop
bound here. `octaveMask` is `1.0` for an active octave and `0.0` for an
inactive one, so only the requested number of layers contributes to `n`.

For octave indices 0 through 3, the frequencies are `4`, `8`, `16`, and
`32`; their amplitudes are `1`, `0.5`, `0.25`, and `0.125`. Multiplying the
UV by a higher frequency makes the noise vary more rapidly across the mesh.
Each octave adds finer detail with less influence on the total height.

Each noise value is in `[0, 1)`. With all four octaves active, the sum is
approximately in `[0, 1.875)`, since the amplitudes sum to
`1 + 0.5 + 0.25 + 0.125 = 1.875`. The code does not normalize this sum.

### 9. Displace the vertex and transform it

```glsl
modifiedPosition.z -= n * terrainHeight;

vec4 worldPos = world * vec4(modifiedPosition, 1.0);

vPosition = worldPos.xyz;
vNormal = normalize(mat3(world) * normal);
v_uv = uv;

gl_Position = worldViewProjection * vec4(modifiedPosition, 1.0);
```

The combined noise is multiplied by `2.5` and subtracted from local Z. Thus,
the displacement is along negative local Z, with a maximum magnitude just
under `1.875 * 2.5 = 4.6875` local units when all four octaves are active.
The actual world-space direction depends on how the host orients the object.

`worldPos` is the displaced point transformed to world space. It is passed
to the fragment shader as `vPosition`. The input normal is transformed with
the upper-left 3-by-3 part of `world` and passed as `vNormal`; however, the
fragment shader rebuilds its normal from `vPosition`, so this varying does
not determine the current lighting.

Finally, `worldViewProjection` transforms the displaced local point into
clip space. The host must provide compatible matrices and geometry for the
terrain to appear in the intended orientation.

## Fragment shader: calculate lighting and terrain color

### 1. Declare the inputs, uniforms, and output

```glsl
#version 300 es
precision highp float;

in vec3 vNormal;
in vec3 vPosition;
in vec2 v_uv;

uniform vec3 lightPosition;
uniform vec3 lightColor;
uniform vec3 objectColor;

out vec4 fragColor;
```

The fragment shader runs for each fragment produced by rasterizing the mesh.
`vPosition` is the interpolated world-space position used for lighting.
`lightPosition` and `lightColor` describe the point light in the same world
coordinate system. `fragColor` is the output RGBA color.

`vNormal`, `v_uv`, and `objectColor` are declared but not used by the current
shader. The surface normal is reconstructed below; the material colors are
the local `grassColor` and `dirtColor` values instead of `objectColor`.

### 2. Reconstruct the normal from the displaced surface

```glsl
vec3 dx = dFdx(vPosition);
vec3 dy = dFdy(vPosition);
vec3 normal = normalize(cross(dx, dy));
if (normal.y < 0.0) {
    normal = -normal;
}
```

The vertex shader's input normals describe the original mesh and do not
capture the new slopes introduced by displacement. `dFdx` and `dFdy` estimate
how the interpolated world-space position changes across neighboring screen
fragments. Their cross product is perpendicular to the local surface;
`normalize` makes it a unit vector.

The cross-product direction depends on vertex winding and screen-space
derivatives. The conditional flips it when its Y component is negative, so
the resulting normal points toward positive world Y. This follows the
shader's assumption that world up is `+Y` and requires the terrain to be
oriented consistently with that convention.

### 3. Calculate point-light diffuse illumination

```glsl
vec3 lightDir = normalize(lightPosition - vPosition);
float diff = max(dot(normal, lightDir), 0.0);
vec3 diffuse = diff * lightColor;
```

`lightPosition - vPosition` points from the fragment toward the light.
The dot product is large when the normal faces the light and negative when
it faces away. `max(..., 0.0)` removes negative values, preventing the
diffuse contribution from becoming negative. The result is scaled by
`lightColor`.

### 4. Add ambient and upward-facing fill light

```glsl
float ambientStrength = 0.28;
vec3 ambient = ambientStrength * lightColor;
float skyFill = max(normal.y, 0.0) * 0.18;
vec3 lighting = ambient + diffuse + skyFill * lightColor;
```

Ambient light adds a base contribution independent of the light direction,
so shaded regions are not completely black. `skyFill` adds up to another
`0.18` times the light color to surfaces facing world up; vertical surfaces
receive less of this fill. These terms are added to the diffuse light to
form the final lighting multiplier.

### 5. Choose grass or dirt based on the slope

```glsl
vec3 grassColor = vec3(0.15, 0.55, 0.18);
vec3 dirtColor = vec3(0.45, 0.28, 0.12);
float slopeStart = 0.4;
float slopeEnd = 0.55;

float slope = 1.0 - abs(normal.y);
float t = smoothstep(slopeStart, slopeEnd, slope);
vec3 baseColor = mix(grassColor, dirtColor, t);
```

These RGB values define the material colors. Because the normal was oriented
toward positive Y, `normal.y` is near `1.0` on a flat upward-facing surface
and closer to `0.0` on a steep surface. For a normalized normal, its Y
component is the cosine of the angle between the surface normal and world up.
So `1.0 - abs(normal.y)` is a convenient steepness measure: it is near zero
when the surface faces straight up and approaches one as the surface becomes
vertical. It is a normal-based blend control, not the usual geometric grade
(rise divided by run).

In this cross-section, the normal is perpendicular to the surface. As the
surface tilts away from horizontal, its normal tilts away from world up by
the same angle:

```text
                    world up (+Y)
                         ↑

  Flat surface          Inclined surface        Vertical surface
    ↑ normal                ↖ normal                ← normal
  ____________                 /                      |
```

In the shader, the four key values divide this measure into color zones:

```text
steepness: 0                 0.40          0.475         0.55                1
           |------------------|--------------|-------------|-----------------|
blend t:   0                  0              0.5           1                   1
color:     grass              grass          half-and-half dirt                dirt
                              <--- smooth grass-to-dirt transition --->
```

The thresholds correspond approximately to surface angles of `53.1°`
(`normal.y = 0.6`) and `63.3°` (`normal.y = 0.45`) from horizontal. The
middle of the blend, `slope = 0.475`, is about `58.3°` from horizontal
(`normal.y = 0.525`). These are approximate because the shader uses a smooth
nonlinear ramp, not a direct angle comparison.

`smoothstep` maps the range from `0.4` to `0.55` into a blend weight `t`:
below `0.4`, `t` is zero (all grass); above `0.55`, `t` is one (all dirt).
Between them it eases smoothly. For example, at `slope = 0.475`, `t = 0.5`,
so `mix` selects an equal blend of the two colors:

| Surface example | `abs(normal.y)` | `slope` | Approx. dirt blend `t` | Result |
| --- | ---: | ---: | ---: | --- |
| Flat (`0°`) | 1.000 | 0.000 | 0.00 | Grass |
| Moderate (`45°`) | 0.707 | 0.293 | 0.00 | Grass |
| Blend midpoint (`58.3°`) | 0.525 | 0.475 | 0.50 | Half grass, half dirt |
| Vertical (`90°`) | 0.000 | 1.000 | 1.00 | Dirt |

The earlier normal flip points the reconstructed normal toward positive Y;
`abs` also makes the slope calculation insensitive to the sign of its Y
component.

### 6. Apply lighting and output an opaque color

```glsl
vec3 result = lighting * baseColor;
fragColor = vec4(result, 1.0);
```

Multiplying the base color by the lighting scales its brightness according
to the diffuse, ambient, and fill contributions. The RGB result is written
with alpha `1.0`, making the terrain fully opaque.

## What to look for

At first, the mesh has broad shapes from the lowest-frequency noise. Every
five seconds, a finer octave is added, so the surface gains increasingly
small variation. Flat regions remain mostly green; steeper slopes transition
toward brown. A sparse mesh may look faceted because the GPU only interpolates
between displaced vertices, while a denser mesh can represent finer terrain
features.
