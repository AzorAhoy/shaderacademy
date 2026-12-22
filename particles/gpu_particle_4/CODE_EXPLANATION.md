# GPU Particle 4: Gravity, Floor, and Sphere Boundary

Open the [interactive particle demo](./particle-demo.html) to step through
gravity, a floor collision, or a sphere collision. It illustrates the
[compute shader](./comp.wgsl) in the X/Y plane (`z = 0`) using Canvas 2D,
so no WebGPU setup is needed. It runs the same update equations in JavaScript,
not the WGSL shader itself.

## What WebGPU does here

WebGPU lets an application ask the GPU to run a program. This program is
written in **WGSL**, WebGPU's shading language. It is a **compute shader**:
it updates numbers in memory rather than drawing pixels. Each GPU job
updates one vertex as if it were a particle. This lesson builds on
[GPU Particle 3](../gpu_particle_3/CODE_EXPLANATION.md) by adding a spherical
boundary after the floor check.

## 1. Describe and connect the buffers

A **buffer** is a block of memory on the GPU. The host application supplies
the buffers in the numbered slots declared by the shader.

| Declaration | What it does |
| --- | --- |
| `struct ShaderMetadata` | Describes four `u32` fields (unsigned four-byte integers), totaling 16 bytes. |
| `original_count` | Tells the shader how many vertices to process. |
| `max_output_count` | Describes an intended capacity, but this shader never reads it. It does not limit writes. |
| `padding1`, `padding2` | Fill out the layout. Neither is read. |
| `@group(0) @binding(0)` | Connects `original_scene_mesh_vertices`, a read-only storage buffer of input positions. |
| `@group(0) @binding(1)` | Connects `output_vertices`, a writable storage buffer of corrected positions. |
| `@group(0) @binding(2)` | Connects `metadata`, the read-only settings shared by all jobs (a **uniform**). |
| `@group(0) @binding(3)` | Connects `velocity_buffer`, where the shader reads and writes velocities. |

The three storage buffers are flat `array<f32>` lists. Every position or
velocity occupies three consecutive four-byte floats, or 12 bytes. This is
not the same as `array<vec3<f32>>`, whose elements are spaced 16 bytes apart.
The host must provide room for `original_count` triples in each buffer.

## 2. Read and write one particle

All four helpers start with `let base: u32 = index * 3u;`. The `u` suffix
marks an unsigned integer. Multiplying by three skips over the XYZ triples
for earlier particles. For particle `2`, `base` is `6`, and its X, Y, Z
components are at slots `6`, `7`, `8`.

| Helper | What the following lines do |
| --- | --- |
| `readPosition(index) -> vec3<f32>` | Reads `base + 0u`, `base + 1u`, and `base + 2u` from the input positions and returns them as an XYZ vector. |
| `writePosition(index, position)` | Copies `position.x`, `.y`, and `.z` to those three slots in `output_vertices`. |
| `readVelocity(index) -> vec3<f32>` | Reads the same three offsets from `velocity_buffer` and returns them as an XYZ vector. |
| `writeVelocity(index, v)` | Stores `v.x`, `v.y`, and `v.z` in those same three slots in `velocity_buffer`. |

## 3. Choose the vertex for this job

| Line | What it does |
| --- | --- |
| `@compute @workgroup_size(64)` | Marks the compute entry point and groups jobs into batches of 64 along X. Each job is called an **invocation**. |
| `fn main(@builtin(global_invocation_id) id: vec3<u32>)` | Receives this job's unique XYZ coordinates across the entire dispatch, or launch. |
| `let i = id.x;` | Uses the X coordinate as the vertex index. The host leaves the Y and Z workgroup counts at `1`. |
| `if (i >= metadata.original_count) { return; }` | Skips extra jobs before they touch particle data. For 130 vertices, three groups launch 192 jobs; only indices `0` through `129` do any work. |

## 4. Apply gravity and predict the next position

| Line | What it does |
| --- | --- |
| `var p = readPosition(i);` | Loads the starting position. `var` permits reassignment, though this shader never reassigns `p`. |
| `let v0 = readVelocity(i);` | Loads the starting velocity: how fast the particle moves along each axis. |
| `let dt = 0.016;` | Uses a fixed 16 ms simulation step, roughly one frame at 60 FPS. This does not measure or set the actual frame rate. |
| `let g = 3.0;` | Sets the downward acceleration magnitude. Negative Y is down; gravity changes Y velocity by `-3.0 * 0.016 = -0.048` per step. |
| `let newV = vec3<f32>(v0.x, v0.y - g * dt, v0.z);` | Updates Y velocity and leaves X and Z alone. |
| `var newP = p + newV * dt;` | Converts the updated velocity into a displacement and adds it to the old position. Updating velocity first is called *semi-implicit Euler*. `newP` is mutable so the collision checks can correct it. |

## 5. Stop at the floor

| Line | What it does |
| --- | --- |
| `let floorY = -3.0;` | Places the horizontal floor at Y = -3. |
| `var outV = newV;` | Starts with the gravity-updated velocity; collision responses may change it. |
| `if (newP.y < floorY)` | Checks whether the predicted position went strictly below the floor. |
| `newP.y = floorY;` | Puts the particle back on the floor without undoing this step's X/Z movement. |
| `outV = vec3<f32>(newV.x, 0.0, newV.z);` | Removes vertical velocity instead of bouncing. |
| `let friction = 0.85;` | Chooses to keep 85% of horizontal speed on each floor correction. |
| `outV.x *= friction;` / `outV.z *= friction;` | Slows sliding on both horizontal axes. |
| `if (abs(outV.x) < 0.02 && abs(outV.z) < 0.02)` | Checks that **both** horizontal speeds are small, ignoring their signs. |
| `outV.x = 0.0;` / `outV.z = 0.0;` | Stops the remaining sliding instead of damping it forever. |

## 6. Keep the particle inside the sphere

| Line | What it does |
| --- | --- |
| `let c = vec3(0.0, 0.0, 0.0);` | Puts the center at the origin. |
| `let R = 8.0;` | Sets the radius to eight position units. |
| `let toC = newP - c;` | Despite the name, this vector points **from** the center **to** the particle. It uses the position after the floor check. |
| `if (length(toC) > R)` | Runs the correction only when the particle is strictly outside the sphere. |
| `let n = normalize(toC);` | Makes an outward direction of length one. The distance check ensures this vector is not zero. |
| `newP = c + n * R;` | Moves the particle onto the sphere along that same direction. |
| `outV = outV - dot(outV, n) * n;` | Finds the signed speed along `n` with the dot product, then subtracts that component. This removes radial motion in either direction and leaves motion along the surface, rather than reflecting the particle. |
| `outV *= 0.9;` | Keeps 90% of the remaining velocity to slow the particle down. |

For example, if the predicted position is `(8.1, 0, 0)` with velocity
`(2, 1, 0)` after the floor check, then `n` is `(1, 0, 0)`. The shader
moves the position to `(8, 0, 0)`, subtracts `(2, 0, 0)` from velocity, and
scales the remainder to `(0, 0.9, 0)`.

If both checks run, the sphere acts on the floor-corrected state and can
change its Y position and velocity again. There is no second floor check in
this step. The `TODO` comments above these calculations are stale: the code
already performs the updates.

## 7. Save the results

- `writeVelocity(i, outV);` saves the final velocity for the next dispatch.
- `writePosition(i, newP);` writes the corrected position to the output buffer.
  The input positions are not modified.

To keep particles moving across frames, the host must feed the previous output
positions back as the next input, for example by alternating two distinct
position buffers. Otherwise, each dispatch starts from the original mesh
positions. The demo automatically carries both position and velocity forward
when you step.
