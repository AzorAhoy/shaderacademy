# GPU Particle 2: Moving Vertices with Velocity

This walkthrough follows [comp.wgsl](./comp.wgsl) from top to bottom. If
you're new to WebGPU, think of a **compute shader** as a program that gives
the GPU many small jobs without drawing anything. In this example, each job
reads one vertex's position and velocity, then writes a new position. Unlike
[GPU Particle 1](../gpu_particle_1/CODE_EXPLANATION.md), this version writes
the calculated **position**, not the velocity, to the output buffer.

## 1. Describe the settings shared by every job

```wgsl
struct ShaderMetadata {
    original_count: u32,
    max_output_count: u32,
    padding1: u32,
    padding2: u32,
}
```

- `struct ShaderMetadata` defines the shape of the settings data. Each `u32`
  is a four-byte unsigned integer, so these four fields take 16 bytes.
- `original_count` is the number of source vertices to process.
- `max_output_count` describes an intended output limit, but the shader
  never reads it. It does not cap the number of writes.
- `padding1` and `padding2` fill out the layout and are not read.

## 2. Connect the shader to its buffers

A **buffer** is a block of memory the GPU can access. The host application
binds each buffer to a numbered slot. `@group(0)` puts all four slots in
the same bind group.

| Declaration | What it means |
| --- | --- |
| `@binding(0) var<storage, read> original_scene_mesh_vertices: array<f32>` | Starting positions. The shader can read but not change them. |
| `@binding(1) var<storage, read_write> output_vertices: array<f32>` | Result positions. The binding allows reading and writing, but this shader only writes. |
| `@binding(2) var<uniform> metadata: ShaderMetadata` | Shared, read-only settings with the layout from step 1. |
| `@binding(3) var<storage, read_write> velocity_buffer: array<f32>` | Current velocities. This shader reads them and writes them back unchanged. |

`array<f32>` is a flat list of four-byte floats. Each position or velocity
occupies three consecutive floats, or 12 bytes: `[x0, y0, z0, x1, y1, z1, ...]`.
That differs from `array<vec3<f32>>`, where WGSL spaces elements 16 bytes
apart. Since only `original_count` controls the work, the host must bind
enough space for that many triples in all three storage buffers.

## 3. Read one starting position

```wgsl
fn readPosition(index: u32) -> vec3<f32> {
    let base: u32 = index * 3u;
    return vec3<f32>(
        original_scene_mesh_vertices[base + 0u],
        original_scene_mesh_vertices[base + 1u],
        original_scene_mesh_vertices[base + 2u]
    );
}
```

1. `fn readPosition(index: u32) -> vec3<f32>` takes a vertex index and
   returns three floats as a vector.
2. `index * 3u` finds the first float for that vertex. The `u` suffix marks
   an unsigned integer. For example, vertex `2` starts at index `6`.
3. `base + 0u`, `base + 1u`, and `base + 2u` fetch X, Y, and Z respectively
   (indices `6`, `7`, and `8` for vertex `2`).
4. `vec3<f32>(...)` bundles the three values, and `return` hands the vector
   back to the caller.

## 4. Write one result position

```wgsl
fn writePosition(index: u32, position: vec3<f32>) {
    let base: u32 = index * 3u;
    output_vertices[base + 0u] = position.x;
    output_vertices[base + 1u] = position.y;
    output_vertices[base + 2u] = position.z;
}
```

The function takes an index and a vector. It calculates the same `base` as
the reader. The next three lines unpack `.x`, `.y`, and `.z` into the
corresponding slots in `output_vertices`. There is no return value: the
buffer write is the result.

## 5. Read and write velocity

`readVelocity(index)` mirrors `readPosition`: it computes `base = index * 3u`,
reads X from `base + 0u`, Y from `base + 1u`, and Z from `base + 2u`, then
returns the three floats as a vector. Its source is `velocity_buffer`.

`writeVelocity(index, v)` computes that same `base`, then stores `v.x`,
`v.y`, and `v.z` in those three slots. Unlike the position helpers, both
velocity helpers use the same buffer.

## 6. Start a job and pick its vertex

```wgsl
@compute @workgroup_size(64)
fn main(@builtin(global_invocation_id) id: vec3<u32>) {
    let i = id.x;
    if (i >= metadata.original_count) { return; }
```

1. `@compute` marks `main` as the function WebGPU runs for each compute job.
2. `@workgroup_size(64)` batches the jobs into **workgroups** of 64 along X.
3. `@builtin(global_invocation_id)` gives each job its coordinates across
   the whole dispatch. `let i = id.x` uses the X coordinate as the vertex
   index, so the host should launch workgroups only along X and leave Y and Z
   at `1`.
4. The `if` makes jobs with no corresponding vertex exit before touching
   the position or velocity arrays. For example, 130 vertices need three
   workgroups: 192 jobs start, and indices `130` through `191` return early.

## 7. Move the vertex one step

```wgsl
var p = readPosition(i);
let v = readVelocity(i);
let dt = 0.016;
let newV = v;
let newP = p + dt * newV;
writeVelocity(i, newV);
writePosition(i, newP);
```

1. `var p = readPosition(i)` loads the starting position. `var` allows
   reassignment, though this shader never reassigns `p`.
2. `let v = readVelocity(i)` loads the velocity for the same vertex.
3. `let dt = 0.016` sets a fixed simulation step of 16 milliseconds
   (roughly one frame at 60 FPS). It does not measure elapsed time or set
   the frame rate.
4. `let newV = v` keeps velocity unchanged. There is no gravity or other
   acceleration in this version.
5. `let newP = p + dt * newV` multiplies each velocity component by the
   time step and adds the resulting displacement to the position. The
   `TODO` above this line is already implemented.
6. `writeVelocity(i, newV)` stores the same velocity back in its slot.
7. `writePosition(i, newP)` stores the moved position in the output buffer.
   The original position buffer stays unchanged.

For example, a vertex at `(3, 2, 1)` moving at `(2, 0, -1)` units per second
moves by `(0.032, 0, -0.016)` in one step. The output is approximately
`(3.032, 2, 0.984)`.

## What happens on the next dispatch?

If the host binds the same original positions again, the next dispatch
starts from the same place and produces the same result. To accumulate
motion, the host needs to feed the previous output positions back as the
next input, for example by alternating two separate position buffers.
To see those positions on screen, the host also needs a render pass.
