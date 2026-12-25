# Vertex Position 2: Timed Vertex Collapse

This example moves every vertex toward one point in model space. Each vertex
gets a deterministic pseudo-random speed, so the mesh collapses unevenly over
`u_maxTime`. The fragment shader also changes the surface color from blue to
yellow while applying simple directional lighting.

The repository contains the shaders, not the renderer that supplies the mesh,
matrices, and uniform values. The host must provide those inputs and update
`u_time` over the animation.

## Vertex shader

The [vertex shader](./vert.glsl) takes per-vertex `position`, `normal`, and
`uv` attributes, along with `world` and `worldViewProjection` matrices.
`collapseTarget` is `(1, 2, -2)` in model space; it is transformed along with
the mesh by those matrices.

### 1. Give each vertex a repeatable speed

```glsl
float randomValue = random(position) * 0.7 + 0.3;
```

`random` hashes the vertex's position with a dot product, sine, and `fract`.
The result is a deterministic value in `[0, 1)`, remapped here to `[0.3, 1)`.
Thus, vertices at the same position get the same value, and the value stays
fixed across frames.

### 2. Calculate each vertex's progress

```glsl
float globalProgress = min(u_time / u_maxTime, 1.0);
float vertexProgress = min(globalProgress / randomValue, 1.0);
```

`globalProgress` advances from zero toward one as time approaches
`u_maxTime`. Dividing by `randomValue` makes lower-valued vertices move sooner
and higher-valued vertices move more slowly. Both progress values are capped
at one, so by `u_time == u_maxTime` every vertex has reached the target.

The calculation assumes `u_maxTime` is positive and `u_time` is nonnegative.
There is no lower clamp: negative time can produce negative progress, which
extrapolates the position away from the target. A zero `u_maxTime` also makes
the division invalid.

### 3. Interpolate, transform, and pass data onward

```glsl
vec3 modifiedPosition = mix(position, collapseTarget, vertexProgress);
vec4 worldPos = world * vec4(modifiedPosition, 1.0);

vPosition = worldPos.xyz;
vNormal = normalize(mat3(world) * normal);
v_uv = uv;
gl_Position = worldViewProjection * vec4(modifiedPosition, 1.0);
```

`mix(a, b, t)` linearly interpolates from the original position to the target.
The modified point is transformed to world space for `vPosition`, and to clip
space for `gl_Position`. The normal is transformed using the upper-left 3x3 of
`world` and normalized; this direct transform is suitable when the world
matrix has no non-uniform scale.

The vertex shader also outputs `v_uv`, but the current fragment shader does not
consume `v_uv` or `vPosition`. They can be removed if no other linked shader
stage uses them.

## Fragment shader

The [fragment shader](./frag.glsl) normalizes the interpolated `vNormal`,
lights it from a fixed direction, and blends blue and yellow according to
`u_time`.

```glsl
vec3 lightDir = normalize(vec3(1.0, 1.0, 1.0));
float diff = max(dot(normal, lightDir), 0.3);
vec3 color = mix(baseColor, collapseColor, u_time / u_maxTime) * diff;
fragColor = vec4(color, 1.0);
```

The dot product measures how much the surface faces the light. The `0.3`
minimum keeps even back-facing surfaces from becoming completely dark. The
color blend uses the raw ratio `u_time / u_maxTime`, unlike the vertex shader's
capped progress. Consequently, when time exceeds `u_maxTime`, `mix` extrapolates
beyond yellow rather than holding the target color. To keep the color in sync
with the completed collapse, the host can stop time at `u_maxTime`, or the
shader can clamp the blend factor.

The fragment shader's `u_time` and `u_maxTime` are used only for the color
blend. The `TODO` comments in both shaders describe work that is already
implemented in the active code.
