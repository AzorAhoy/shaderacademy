# Height Map 9: Height-Based Biomes and Slope

This lesson combines animated, multi-octave terrain displacement with
height-based material colors. The [vertex shader](./vert.glsl) adds noise
layers over time and moves each vertex. The [fragment shader](./frag.glsl)
lights the resulting surface, colors it sand at low world heights, grass at
middle heights, and snow at high heights, then blends steep slopes toward
dirt.

This folder contains the shaders, not the mesh or renderer. The host must
provide a sufficiently subdivided mesh with positions and UVs, the transform
matrices, `u_time`, and the light uniforms. The mesh's density limits how
finely the vertex displacement can shape the terrain.

## Key ideas

- **Value noise** creates a repeatable, smoothly interpolated pattern from
  grid coordinates.
- **Octaves** are layers of noise at different frequencies and amplitudes.
  Higher-frequency octaves add finer details.
- **Biomes** here are material-color bands selected by world-space height.
- **Slope blending** uses the reconstructed surface normal to mix steep
  regions toward dirt.
- **World space** is the shared coordinate system used by the transformed
  terrain and light. The fragment shader's height thresholds are measured
  along world Y.

## How the shaders work together

1. The host supplies each vertex's local position, normal, and UV, plus
   transformation matrices and time.
2. The vertex shader samples up to four noise octaves at the UV coordinate.
   One additional octave becomes active every five seconds.
3. It displaces the vertex along local negative Z, transforms the result, and
   passes the world-space position to the fragment shader.
4. The GPU interpolates the varying position across each triangle.
5. The fragment shader estimates a normal from the displaced surface,
   computes lighting, chooses a height-based color, and blends steep areas
   toward dirt.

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
precision. The vertex attributes are:

- `position`: the vertex position in mesh-local coordinates.
- `normal`: the input vertex normal. It is transformed and passed along,
  though the fragment shader reconstructs a normal from the displaced
  positions instead.
- `uv`: the 2D coordinate used to sample the procedural noise. UVs are
  separate from the position coordinates.

### 2. Receive transforms and time

```glsl
uniform mat4 world;
uniform mat4 worldView;
uniform mat4 worldViewProjection;
uniform float u_time;
```

The host sets these uniforms. `world` transforms a point from local to world
space. `worldViewProjection` transforms it to clip space for rasterization.
`u_time` controls how many noise octaves are active. `worldView` is declared
but is not used in this shader.

### 3. Declare the data passed to the fragment shader

```glsl
out vec3 vNormal;
out vec3 vPosition;
out vec2 v_uv;
```

These values are interpolated across each triangle. `vPosition` is the
displaced point in world space and is used by the fragment shader for lighting,
height-based coloring, and normal reconstruction. `vNormal` and `v_uv` are
passed through but are not used by the current fragment shader.

### 4. Hash grid coordinates and create value noise

```glsl
float hash(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}
```

`hash` deterministically maps a 2D coordinate to a pseudo-random value in
`[0, 1)`. It scrambles the coordinates using multiplication, a dot product,
and fractional parts. The same input always produces the same output.

The `noise` function finds the containing integer grid cell, calculates the
position within it, and smooths that local coordinate:

```glsl
vec2 i = floor(p);
vec2 f = fract(p);
vec2 u = f * f * (3.0 - 2.0 * f);
```

It hashes the cell's four corners, then blends between them horizontally and
vertically:

```glsl
float a = hash(i);
float b = hash(i + vec2(1.0, 0.0));
float c = hash(i + vec2(0.0, 1.0));
float d = hash(i + vec2(1.0, 1.0));

return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
```

The smooth interpolation makes neighboring grid cells join into a continuous
pattern instead of visible blocks. One call to `noise` supplies one octave.

### 5. Set terrain parameters and choose the octave count

```glsl
float noiseFrequency = 4.0;
float terrainHeight = 2.5;
float persistence = 0.5;
float lacunarity = 2.0;
float maxOctaves = 4.0;
float secondsPerOctave = 5.0;

float octaveCount = min(floor(u_time / secondsPerOctave) + 1.0, maxOctaves);
```

The parameters set the base noise frequency, displacement scale, and how
each octave changes:

| Parameter | Value | Effect |
| --- | ---: | --- |
| `noiseFrequency` | `4.0` | Starting frequency in UV space |
| `terrainHeight` | `2.5` | Scales the combined noise displacement |
| `persistence` | `0.5` | Halves the amplitude at each next octave |
| `lacunarity` | `2.0` | Doubles the frequency at each next octave |
| `maxOctaves` | `4.0` | Maximum number of layers |
| `secondsPerOctave` | `5.0` | Time interval between layer increases |

`floor` counts completed five-second intervals. Adding one starts with one
octave; `min` caps the count at four:

| `u_time` | Active octaves |
| --- | ---: |
| `0` to less than `5` seconds | 1 |
| `5` to less than `10` seconds | 2 |
| `10` to less than `15` seconds | 3 |
| `15` seconds and later | 4 |

The changes are stepped at the interval boundaries, not gradually animated.
The host is expected to provide nonnegative time.

### 6. Sum the active noise layers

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

The loop has a fixed four-iteration bound, as required for this GLSL loop.
`step` returns `1.0` when the current octave is active and `0.0` otherwise,
so `octaveMask` prevents inactive layers from contributing.

The four possible frequencies are `4`, `8`, `16`, and `32`; the corresponding
amplitudes are `1`, `0.5`, `0.25`, and `0.125`. Higher frequencies make finer
patterns, while lower amplitudes keep those details from overwhelming the
large-scale shape. With all layers active, their weights sum to `1.875`.
Since each noise value is in `[0, 1)`, `n` is approximately in `[0, 1.875)`;
the sum is not normalized.

### 7. Displace the vertex and transform it

```glsl
modifiedPosition.z -= n * terrainHeight;

vec4 worldPos = world * vec4(modifiedPosition, 1.0);

vPosition = worldPos.xyz;
vNormal = normalize(mat3(world) * normal);
v_uv = uv;

gl_Position = worldViewProjection * vec4(modifiedPosition, 1.0);
```

The noise value moves the vertex along local negative Z. With all four
octaves, the displacement magnitude is less than `1.875 * 2.5 = 4.6875`
local units. Whether that direction appears as world-up depends on the
object's transform.

The displaced position is transformed by `world` and sent to the fragment
shader in `vPosition`. The input normal is transformed and passed as
`vNormal`, but the fragment shader instead reconstructs a normal from
`vPosition`. The final line computes the clip-space position used to draw
the vertex.

## Fragment shader: light and color the terrain

### 1. Declare the shader interface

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

The fragment shader runs for each rasterized fragment. `vPosition` is the
interpolated world-space position. `lightPosition` and `lightColor` describe
the light in the same coordinate system. `fragColor` is the final RGBA value.

`vNormal`, `v_uv`, and `objectColor` are declared but unused in this shader.
In particular, the color is built from the local sand, grass, snow, and dirt
values rather than `objectColor`.

### 2. Reconstruct the normal from the displaced surface

```glsl
vec3 dx = dFdx(vPosition);
vec3 dy = dFdy(vPosition);
vec3 normal = normalize(cross(dx, dy));
if (normal.y < 0.0) {
    normal = -normal;
}
```

The original vertex normals do not include the new terrain shape. `dFdx` and
`dFdy` estimate how world position changes between neighboring fragments.
Their cross product is perpendicular to the surface, and `normalize` makes
it a unit vector. The conditional flips it, if necessary, so it points toward
positive world Y. The shader assumes world up is `+Y`.

### 3. Calculate diffuse, ambient, and sky-fill lighting

```glsl
vec3 lightDir = normalize(lightPosition - vPosition);
float diff = max(dot(normal, lightDir), 0.0);
vec3 diffuse = diff * lightColor;

float ambientStrength = 0.28;
vec3 ambient = ambientStrength * lightColor;
float skyFill = max(normal.y, 0.0) * 0.18;
vec3 lighting = ambient + diffuse + skyFill * lightColor;
```

`lightDir` points from the fragment toward the light. The normal-light dot
product controls diffuse brightness; clamping it to zero prevents surfaces
facing away from the light from receiving negative diffuse light. Ambient
light adds a base level everywhere. `skyFill` adds up to `0.18` times the
light color to upward-facing surfaces.

### 4. Define the material colors and height bands

```glsl
vec3 sandColor = vec3(0.90, 0.80, 0.50);
vec3 grassColor = vec3(0.15, 0.55, 0.18);
vec3 snowColor = vec3(0.92, 0.94, 0.98);
vec3 dirtColor = vec3(0.45, 0.28, 0.12);

float sandStart = 0.5;
float sandEnd = 1.1;
float grassStart = 2.5;
float grassEnd = 3.4;
```

The RGB vectors are the sand, grass, snow, and dirt material colors. The
thresholds are positions along **world Y**, in the host scene's world units.
The smooth transition bands are `0.5` to `1.1` for sand-to-grass and `2.5`
to `3.4` for grass-to-snow.

### 5. Blend the base biome color using world height

```glsl
float height = vPosition.y;

vec3 heightColor = sandColor;
heightColor = mix(heightColor, grassColor, smoothstep(sandStart, sandEnd, height));
heightColor = mix(heightColor, snowColor, smoothstep(grassStart, grassEnd, height));
```

`height` comes from the fragment's world-space Y coordinate. Starting with
sand, the first `smoothstep` gradually changes the color to grass between
`0.5` and `1.1`. The second gradually changes the current color to snow
between `2.5` and `3.4`:

```text
world Y:   below 0.5       0.5 to 1.1       1.1 to 2.5       2.5 to 3.4       above 3.4
color:     sand            sand -> grass   grass             grass -> snow    snow
```

`smoothstep` is zero below its lower threshold and one above its upper
threshold, with a smooth curve between them. The second mix starts from
`heightColor`, so snow replaces the grass-biome color progressively at high
altitudes.

The vertex shader displaces local Z, while this fragment shader selects
biomes by world Y. For the bands to track terrain elevation, the host's world
transform must orient that displacement so it affects world Y. Otherwise,
the colors still follow world height, but may not follow the displaced
terrain heights as intended.

### 6. Blend steep slopes toward dirt

```glsl
float slope = 1.0 - abs(normal.y);
float slopeT = smoothstep(slopeStart, slopeEnd, slope);
vec3 baseColor = mix(heightColor, dirtColor, slopeT);
```

Because `normal` is normalized and oriented toward positive Y, `normal.y`
is near one on flat upward-facing ground and smaller on steep faces. The
expression `1.0 - abs(normal.y)` therefore approaches zero on flat areas and
one on vertical faces. It is a normal-based steepness measure rather than
the geometric grade (rise divided by run).

Here, the dirt blend begins at `slope = 0.4` and reaches full strength at
`slope = 0.55`. `smoothstep` creates a soft transition between those values.
`mix(heightColor, dirtColor, slopeT)` preserves the sand/grass/snow color on
flat terrain and gradually replaces it with dirt on steeper terrain:

```text
flat ground                         steep ground
height-based color                  dirt
      |                                |
      +------ gradual slope blend ----+
```

The slope blend is applied after the height-based biome blends. So a steep
high-altitude face becomes dirt rather than remaining snow; a steep low-altitude
face becomes dirt rather than remaining sand.

### 7. Apply lighting and write the final color

```glsl
vec3 result = lighting * baseColor;
fragColor = vec4(result, 1.0);
```

The lighting multiplier changes the brightness of the selected material.
Alpha is set to `1.0`, making the output fully opaque.

## What to look for

At the start, the terrain has the broadest noise shape. Every five seconds,
another finer layer appears, up to four layers total. If the world transform
maps displacement to world Y, low areas appear sand-colored, middle elevations
grass-colored, and high areas snow-colored. Steep faces blend toward brown
dirt regardless of their height band. A coarse mesh may look faceted because
the vertex shader only displaces its existing vertices.
