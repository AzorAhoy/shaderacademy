# GPU Particle 6: Two Sources of Gravity

Open the [interactive demo](./particle-demo.html) to step through the
combined pull, speed cap, and sphere collision. It runs the same update
math in JavaScript and shows an X/Y view of the 3D motion. It does not run
WGSL or require WebGPU.

## What WebGPU does here

**WebGPU** is the API the host application uses to give the GPU work.
**WGSL** is the language used in [comp.wgsl](./comp.wgsl). This is a
**compute shader**: it updates numbers in memory without drawing anything.
Each GPU job treats one mesh vertex as a particle. A separate render pass
would draw the updated positions.

Unlike [GPU Particle 5](../gpu_particle_5/CODE_EXPLANATION.md), this shader
pulls toward two points instead of the origin. The sphere that encloses
the particles is still centered at the origin.

## 1. Describe the settings and bind the buffers

A **buffer** is a block of memory the GPU can access. `@group(0)` puts all
four resources in one bind group; the host connects each buffer to its
numbered `@binding` slot.

| Declaration | What it does |
| --- | --- |
| `struct ShaderMetadata` | Defines four `u32` fields. A `u32` is a four-byte unsigned integer, so the layout takes 16 bytes. |
| `original_count` | Number of vertices to process. |
| `max_output_count` | Intended output capacity, but the shader never reads it or uses it to limit writes. |
| `padding1`, `padding2` | Fill out the metadata layout. Neither is read. |
| `@binding(0) var<storage, read>` | Reads starting positions from `original_scene_mesh_vertices`. |
| `@binding(1) var<storage, read_write>` | Writes updated positions to `output_vertices`. The binding allows reads, but this shader does not use them. |
| `@binding(2) var<uniform>` | Reads the shared settings from `metadata`. The shader cannot change them. |
| `@binding(3) var<storage, read_write>` | Reads and updates each particle's velocity in `velocity_buffer`. |

The three storage buffers use `array<f32>`, a flat list of four-byte
floating-point numbers. An XYZ triple occupies 12 consecutive bytes, unlike
an `array<vec3<f32>>`, where WGSL spaces elements 16 bytes apart. The host
must provide room for at least `original_count` triples in each of these
three buffers.

## 2. Read and write XYZ triples

Each of the four helpers starts with `let base: u32 = index * 3u;`.
Multiplying by three skips the XYZ triples of the preceding particles;
the `u` suffix marks an unsigned integer. For particle `2`, `base` is `6`,
and its three floats are at indices `6`, `7`, and `8`.

| Helper | What its remaining lines do |
| --- | --- |
| `readPosition(index) -> vec3<f32>` | Reads `base + 0u`, `base + 1u`, and `base + 2u` from the starting-position buffer. `vec3<f32>(...)` bundles them in XYZ order and `return` hands the vector back. |
| `writePosition(index, position)` | Stores `position.x`, `.y`, and `.z` in those three slots in `output_vertices`. |
| `readVelocity(index) -> vec3<f32>` | Reads the same three offsets from `velocity_buffer` and returns an XYZ vector. |
| `writeVelocity(index, v)` | Writes `v.x`, `.y`, and `.z` to those three slots in `velocity_buffer`. |

## 3. Pick one vertex per GPU job

| Line | What it does |
| --- | --- |
| `@compute @workgroup_size(64)` | Marks the compute entry point and groups jobs into batches of 64 along X. One job is called an **invocation**. |
| `fn main(@builtin(global_invocation_id) id: vec3<u32>)` | Receives the job's XYZ coordinates across the whole **dispatch**, or launch. |
| `let i = id.x;` | Uses the X coordinate as the vertex index. The host dispatches along X and leaves the Y and Z workgroup counts at `1`. |
| `if (i >= metadata.original_count) { return; }` | Stops extra jobs before they access particle data. For 130 vertices, three workgroups launch 192 jobs, and jobs `130` through `191` exit here. |
| `var p = readPosition(i);` | Loads the starting position. `var` permits reassignment, though this shader never changes `p`. |
| `let v0 = readVelocity(i);` | Loads the starting velocity: movement per second along each axis. |
| `let dt = 0.016;` | Sets a fixed 16 ms simulation step, roughly one frame at 60 FPS. It neither measures elapsed time nor sets the frame rate. |

## 4. Calculate the two gravity pulls

| Line | What it does |
| --- | --- |
| `let center1 = vec3<f32>(3.0, 3.0, 0.0);` | Places the first gravity source at `(3, 3, 0)`. |
| `let center2 = vec3<f32>(-3.0, 0.0, 1.0);` | Places the second at `(-3, 0, 1)`. It is one unit out of the `z = 0` plane. |
| `let k1 = 5.0;` / `let k2 = 10.0;` | Sets the strengths. At equal distances, the second pull is twice as strong. A closer source can still pull harder. |
| `let eps = 0.01;` | Adds a small positive value to each squared-distance denominator, keeping the magnitude finite as distance approaches zero. |
| `let d1 = center1 - p;` / `let d2 = center2 - p;` | Builds arrows from the particle **toward** each source. |
| `let r1 = length(d1);` / `let r2 = length(d2);` | Measures each arrow's length: the 3D distance to that source. |
| `let dir1 = normalize(d1);` / `let dir2 = normalize(d2);` | Makes each arrow one unit long so it supplies only a direction. |
| `let force1 = k1 / ((r1 * r1) + eps) * dir1;` | Scales the first direction by its strength divided by squared distance plus `eps`. Away from the source, doubling the distance makes the pull roughly four times weaker. |
| `let force2 = k2 / ((r2 * r2) + eps) * dir2;` | Applies the same formula to the second source. Both vectors act as accelerations in the next step. |

The denominator stays positive, but `eps` does **not** protect
`normalize` at an exact source position: a zero-length arrow has no
direction. The demo skips that source's pull at its exact center. The WGSL
does not guard this case.

## 5. Update speed and position

| Line | What it does |
| --- | --- |
| `var newV = v0 + (force1 + force2) * dt;` | Adds the two acceleration arrows, multiplies by elapsed simulation time, and adds that velocity change to the old velocity. The pulls can reinforce or partly cancel one another. |
| `let vmax : f32 = 11.0;` | Sets the maximum speed to 11 position units per second. |
| `let speed = length(newV);` | Measures the 3D length of the candidate velocity vector. |
| `if (speed > vmax)` | Enters the cap only when the candidate is faster than the limit. |
| `newV *= vmax / speed;` | Shrinks all components by the same ratio. This changes speed while preserving direction. For example, `(12, 0, 0)` becomes `(11, 0, 0)`. |
| `var newP = p + newV * dt;` | Moves the particle using the updated, capped velocity. Updating velocity first is called *semi-implicit Euler*. |
| `let floorY = -3.0;` | Declares an old floor height but never uses it; there is no floor collision or floor friction. |
| `var outV = newV;` | Keeps the updated velocity unless the sphere correction changes it. |

## 6. Keep the particle inside the sphere

| Line | What it does |
| --- | --- |
| `let c = vec3<f32>(0.0, 0.0, 0.0);` / `let R = 8.0;` | Defines the boundary's center and radius, independent of the two gravity sources. |
| `let toC = newP - c;` / `let dist = length(toC);` | Finds the arrow from the origin to the predicted position and measures its length. |
| `if (dist > R)` | Corrects only predictions strictly outside the sphere. |
| `let n = normalize(toC);` | Makes a unit arrow pointing outward from the sphere. The distance check guarantees a nonzero arrow here. |
| `newP = c + n * R;` | Places the particle on the surface along that arrow. |
| `outV = outV - dot(outV, n) * n;` | Measures the signed speed along `n` and subtracts that part of the velocity. This removes radial motion in **either** direction, leaving motion along the surface instead of a bounce. |
| `outV *= 0.9;` | Keeps 90% of the remaining velocity on collision. |
| `writeVelocity(i, outV);` / `writePosition(i, newP);` | Saves the final velocity and position to their respective buffers. |

The `TODO` comments about gravity and movement describe calculations that
already run. To see motion accumulate, the host needs to read the previous
output positions on the next dispatch, for example by alternating two
position buffers and reusing the velocity buffer. Otherwise, the input
positions start from the original mesh again. The demo carries both
position and velocity forward automatically.
