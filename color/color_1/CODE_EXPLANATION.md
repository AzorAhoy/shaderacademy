# Color 1: Animated Hue Rotation

This example animates a texture's colors by moving each sampled color around
the hue wheel. The cycle takes five seconds. The shader changes hue without
changing HSV saturation or value, and it copies the original alpha to the
output.

## Vertex shader

The [vertex shader](./vert.glsl) copies `position` into `gl_Position` without
applying a transform. The host must therefore supply positions in clip space.
The shader also passes `uv` to `v_uv`. The GPU interpolates `v_uv` across each
triangle so the fragment shader receives a texture coordinate for each
fragment.

## Fragment shader

The [fragment shader](./frag.glsl) takes two uniforms: `u_texture`, the source
texture, and `u_time`, the elapsed time in seconds. The host binds the texture
and updates the time to animate the effect.

### 1. Sample the source and convert RGB to HSV

```glsl
vec4 texColor = texture(u_texture, v_uv);
vec3 hsv = rgb2hsv(texColor.rgb);
```

RGB mixes red, green, and blue channel intensities. HSV separates the color
into three components so the shader can change just one of them:

| Component | Meaning |
| --- | --- |
| `hsv.x` | **Hue**: position around the color wheel, normalized to `[0, 1)` |
| `hsv.y` | **Saturation**: how far the color is from gray at the same value |
| `hsv.z` | **Value**: the largest of the three RGB channels (not perceived brightness) |

Inside `rgb2hsv`, `step` produces `0` or `1` and `mix` uses that result to
select between two arrangements of the channels, without `if` statements.
The first comparison picks the larger of green and blue; the second compares
it with red. The resulting `q.x` holds the largest channel, and
`d = q.x - min(q.w, q.y)` is the gap between the largest and smallest.
The shader divides that gap by the value to get saturation. The dominant
channel selects a sector of the hue wheel, and the difference between the
other two channels locates the hue within that sector.

The small constant `e` is intended to guard against division by zero for
gray or black inputs. The fragment shader uses `mediump`, so `1.0e-10` may
round to zero on hardware with limited floating-point precision.

### 2. Shift the hue and wrap it around the wheel

```glsl
float hueRotation = fract(u_time / 5.0);
hsv.x = fract(hsv.x + hueRotation);
```

`fract(x)` returns the fractional part of `x`. The first call creates a
repeating offset from `0` up to (but not including) `1`. The second wraps the
shifted hue into the same range: for example, `0.8 + 0.5` wraps to `0.3`.
Saturation and value are left untouched.

| Elapsed time | Hue offset | Result for a pure red input |
| --- | --- | --- |
| 0 seconds | `0.0` | Red |
| 2.5 seconds | `0.5` | Cyan |
| 5 seconds | `0.0` | Red again |

The wrap does not cause a jump in color: hue `1` is the same point on the
wheel as hue `0`.

### 3. Convert back to RGB and preserve alpha

```glsl
vec3 rgb = hsv2rgb(hsv);
fragColor = vec4(rgb, texColor.a);
```

`hsv2rgb` uses three phase-shifted ramps to build the red, green, and blue
channels for the new hue. It blends between white and that fully saturated
color using saturation, then scales the result by value. In the HSV model,
a gray pixel stays gray as the hue changes because its saturation is zero.
The final line combines the new RGB with the texture's original alpha rather
than modifying transparency.

The `TODO` comments in the fragment shader are stale: the code already uses
the sampled RGB, rotates and wraps the hue, and outputs the converted color.
