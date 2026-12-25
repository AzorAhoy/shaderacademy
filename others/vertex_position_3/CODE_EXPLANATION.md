# Vertex Position 3: Sinusoidal Height Surface

This example replaces each vertex's local Z coordinate with a sine-based
height, transforms the resulting position, and shades it with a diffuse point
light. It assumes the mesh is a grid in the local XY plane, with Z serving as
height. The repository contains the shaders but not the renderer that supplies
the mesh, matrices, and light values.

## Vertex shader

The [vertex shader](./vert.glsl) keeps each vertex's X and Y coordinates and
sets its Z coordinate with `getHeight`:

```glsl
float getHeight(float x, float y) {
    return sin(x);
}

vec3 modifiedPosition = position;
modifiedPosition.z = getHeight(modifiedPosition.x, modifiedPosition.y);
```

The current height function ignores `y`. Since `sin` takes radians and ranges
from `-1` to `1`, the surface repeats every `2 * pi` local X units and has
height between `-1` and `1`. The original Z coordinate is overwritten, and
the shader does not use time, so this is a static deformation.

### Estimate a slope from nearby samples

```glsl
float d = 0.01;
float dy_dx = (
    getHeight(position.x + d, position.y)
    - getHeight(position.x - d, position.y)
) / (2.0 * d);
```

This is a central finite difference: it estimates the change in height per
unit of X by sampling on both sides of the vertex. Because the height is stored
in Z, the quantity is more accurately named `dz_dx`; for `sin(x)` it
approximates `cos(x)`. The step `d` controls the sampling distance and should
be chosen relative to the mesh's coordinate scale.

### Build and transform the surface normal

The shader currently constructs:

```glsl
vec3 tangentX = normalize(vec3(1.0, dy_dx, 0.0));
vec3 tangentZ = normalize(vec3(0.0, 0.0, 1.0));
vec3 newNormal = normalize(cross(tangentX, tangentZ));

vNormal = mat3(transpose(inverse(world))) * newNormal;
```

`cross(a, b)` produces a vector perpendicular to both tangent vectors.
`transpose(inverse(mat3(world)))` is the inverse-transpose normal transform,
which preserves normal perpendicularity under non-uniform scale or shear when
the world transform is nonsingular. The fragment shader normalizes the
interpolated `vNormal` before using it.

**The current tangent construction does not match the position deformation.**
The displaced surface is `z = sin(x)` over the XY plane, but
`tangentX = (1, dz/dx, 0)` and `tangentZ = (0, 0, 1)` describe a height change
along Y over an XZ plane. As a result, the lighting normal can disagree with
the visible surface. For the actual XY-domain surface, suitable tangents are
`(1, 0, dz/dx)` and `(0, 1, dz/dy)`; here `dz/dy` is zero because `getHeight`
does not depend on Y. Their cross product points along the positive-Z side of
the surface.

### Send the deformed vertex through the pipeline

```glsl
vPosition = vec3(world * vec4(modifiedPosition, 1.0));
gl_Position = worldViewProjection * vec4(modifiedPosition, 1.0);
```

The first expression transforms the deformed point to world space for
lighting. The second transforms the same point to clip space for rasterization.
`worldView` is declared but unused; the `normal` attribute is also unused
because the shader calculates a replacement normal. The UV is passed through
as `v_uv`, but the current fragment shader does not consume it.

## Fragment shader

The [fragment shader](./frag.glsl) uses the interpolated world-space position
and normal to calculate a Lambert-style diffuse response:

```glsl
vec3 normal = normalize(vNormal);
vec3 lightDir = normalize(lightPosition - vPosition);
float diff = max(dot(normal, lightDir), 0.0);
vec3 result = diff * lightColor * objectColor;
fragColor = vec4(result, 1.0);
```

`lightPosition` and `vPosition` must use the same coordinate space; the
vertex shader supplies `vPosition` in world space. The dot product is strongest
when the normal faces the light, and `max` removes negative contributions when
the surface faces away. The result multiplies the diffuse amount, light color,
and object color. This shader has no ambient term, distance attenuation, or
specular highlight, so unlit sides can be black. It assumes the light does
not coincide with the fragment position, since that would make
`normalize(lightPosition - vPosition)` undefined.
