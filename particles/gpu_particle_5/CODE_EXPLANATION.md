# GPU Particle 5: Gravity Toward the Center

Open the [interactive demo](./particle-demo.html) to step through a fall
toward the center, a pass below the old floor, or a collision with the
sphere. It illustrates the shader's math in the X/Y plane (`z = 0`) using
JavaScript and Canvas 2D. It does not run the WGSL shader or require WebGPU.

## What WebGPU does here

**WebGPU** is the API the host application uses to give the GPU work.
**WGSL** is the language used in [comp.wgsl](./comp.wgsl). This is a
**compute shader**: it updates numbers in memory without drawing anything.
Each GPU job treats one mesh vertex as a particle, reads its position and
velocity, and saves the updated values. A separate render pass would draw
the results.

Unlike [GPU Particle 4](../gpu_particle_4/CODE_EXPLANATION.md), gravity
pulls toward the origin rather than down the Y axis. The sphere still
limits how far a particle can travel, but there is no active floor.

## 1. Describe the settings and bind the buffers

A **buffer** is a block of memory the GPU can access. The host connects
buffers to numbered slots called **bindings**. Here, `@group(0)` puts all
four slots in the same bind group.

| Declaration | What it does |
| --- | --- |
| `struct ShaderMetadata` | Defines the layout of the settings. Each `u32` is a four-byte unsigned integer, so four fields take 16 bytes. |
| `original_count` | Gives the number of vertices to process. |
| `max_output_count` | Describes the intended output capacity, but the shader never reads it. |
| `padding1`, `padding2` | Fill out the metadata layout. Neither field is read. |
| `@binding(0)` | `original_scene_mesh_vertices` holds input positions. `storage, read` means the shader cannot write to it. |
| `@binding(1)` | `output_vertices` receives updated positions. `storage, read_write` allows both operations, but the shader only writes here. |
| `@binding(2)` | `metadata` is a `uniform`: settings the shader can read but not change. |
| `@binding(3)` | `velocity_buffer` holds one velocity per vertex. The shader both reads and writes it. |

The three storage buffers use `array<f32>`: flat arrays of four-byte
floating-point numbers. Each position or velocity is stored as three
consecutive values (`x, y, z`), taking 12 bytes. A WGSL
`array<vec3<f32>>` instead spaces elements 16 bytes apart. The host must
provide room for `original_count` triples in each storage buffer, since
`max_output_count` does not guard the writes.

## 2. Read and write one particle

All four helpers start with `let base: u32 = index * 3u;`. The `u` suffix
marks an unsigned integer. Multiplying by three converts a vertex index to
its first float index: vertex `2` uses slots `6`, `7`, and `8`.

| Helper | What the remaining lines do |
| --- | --- |
| `readPosition(index) -> vec3<f32>` | Reads `base + 0u`, `base + 1u`, and `base + 2u` from the input buffer. `vec3<f32>(...)` bundles them in X, Y, Z order, and `return` passes the vector back. |
| `writePosition(index, position)` | Copies `position.x`, `.y`, and `.z` to those three slots in `output_vertices`. |
| `readVelocity(index) -> vec3<f32>` | Reads the same three offsets from `velocity_buffer` and returns them as a vector. |
| `writeVelocity(index, v)` | Copies `v.x`, `.y`, and `.z` into those slots in `velocity_buffer` for a later dispatch to read. |

## 3. Pick the particle for this job

| Line | What it does |
| --- | --- |
| `@compute @workgroup_size(64)` | Marks the compute entry point and groups jobs into batches of 64 along X. One job is called an **invocation**. |
| `fn main(@builtin(global_invocation_id) id: vec3<u32>)` | Receives the job's coordinates across the whole **dispatch**, or launch. |
| `let i = id.x;` | Uses the X coordinate as the vertex index. The host dispatches along X and leaves the Y and Z workgroup counts at `1`. |
| `if (i >= metadata.original_count) { return; }` | Stops jobs that have no vertex. With 130 vertices, three groups launch 192 jobs, and jobs `130` through `191` exit before accessing particle data. |

## 4. Pull toward the center and advance

| Line | What it does |
| --- | --- |
| `var p = readPosition(i);` | Reads the starting position. `var` permits reassignment, although `p` never changes here. |
| `let v0 = readVelocity(i);` | Reads the starting velocity: speed and direction along the three axes. |
| `let dt = 0.016;` | Uses a fixed 16 ms step. It does not measure elapsed time or control the frame rate. |
| `let g = 20.0;` | Sets the acceleration magnitude. It is constant, not stronger near the center or weaker farther away. |
| `let center = vec3<f32>(0.0, 0.0, 0.0);` | Puts the source of gravity at the origin. |
| `let n = normalize(p - center);` | Builds a unit-length arrow pointing from the center **out toward** the starting position. |
| `let newV = v0 - n * g * dt;` | Subtracts the outward arrow scaled by `g * dt = 0.32`, so the velocity change points **inward**. |
| `var newP = p + newV * dt;` | Advances the particle using the updated velocity, a method called *semi-implicit Euler*. `newP` is mutable so the boundary check can correct it. |
| `let floorY = -3.0;` | Declares the old floor height but never uses it. There is no floor collision or floor friction in this shader. |
| `var outV = newV;` | Starts with the gravity-updated velocity. Only the sphere check may change it. |

For example, a particle at `(4, 0, 0)` starting at rest gets a velocity of
`(-0.32, 0, 0)` and moves to `(3.99488, 0, 0)` in one step. A particle on
the opposite side gets a push in the opposite direction.

**At the exact center:** `p - center` is the zero vector, which has no
direction to normalize. The WGSL does not guard this case, so it does not
define a reliable update there. The demo explicitly skips the gravity push
at the exact center to keep the illustration usable.

## 5. Correct a particle that leaves the sphere

| Line | What it does |
| --- | --- |
| `let c = vec3<f32>(0.0, 0.0, 0.0);` | Places the sphere at the same origin as the gravity source. |
| `let R = 8.0;` | Sets the radius to eight position units. |
| `let toC = newP - c;` | Despite its name, points from the center **to** the predicted position. |
| `let dist = length(toC);` | Measures the predicted position's distance from the center. |
| `if (dist > R)` | Corrects only positions strictly outside the sphere. |
| `let n = normalize(toC);` | Creates a new outward unit arrow from the predicted position. This is separate from the gravity arrow, which used the starting position. |
| `newP = c + n * R;` | Moves the particle to exactly one radius from the center in that direction. |
| `outV = outV - dot(outV, n) * n;` | `dot(outV, n)` measures signed speed along the outward arrow. Subtracting that component removes radial motion in **either** direction and leaves motion along the surface. This is a slide, not a bounce. |
| `outV *= 0.9;` | Keeps 90% of that remaining velocity. This damping happens only when the position is corrected. |

For example, if the prediction is `(8.1, 0, 0)` with velocity `(2, 1, 0)`,
the sphere correction moves the particle to `(8, 0, 0)`. It subtracts
`(2, 0, 0)` from the velocity, then scales the remainder to `(0, 0.9, 0)`.

## 6. Save the results and run another step

- `writeVelocity(i, outV);` saves the final velocity for that particle.
- `writePosition(i, newP);` saves the final position in the output buffer;
  it does not modify the input positions.

To accumulate movement, the host needs to feed the previous output
positions back as the next input, for example by alternating two separate
position buffers and reusing the velocity buffer. Otherwise, the positions
start from the original mesh again each time. The demo carries both values
forward automatically when you step.
