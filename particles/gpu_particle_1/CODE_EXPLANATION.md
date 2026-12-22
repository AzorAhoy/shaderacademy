# GPU Particle 1: Line-by-Line Compute Shader Walkthrough

This guide follows the [WGSL compute shader](./comp.wgsl) from top to bottom.
It explains both what each block is for and what this particular shader
actually does.

## Before reading the code

**WebGPU** is the API the application uses to give work to the GPU.
**WGSL** (WebGPU Shading Language) is the language used to write this shader.
A **compute shader** processes data without drawing anything. The application
must create and bind the buffers, dispatch the shader, and use a separate
render pass if it wants to show the results on screen.

Think of each source vertex as one particle. The intended job is to read that
particle's position and velocity, calculate an update, and store the results.
There is an important bug in the current example: the shader calculates a new
position, but writes the velocity to the output buffer instead.

## 1. Describe the shared settings

```wgsl
struct ShaderMetadata {
    original_count: u32,
    max_output_count: u32,
    padding1: u32,
    padding2: u32,
}
```

- `struct ShaderMetadata { ... }` defines a named group of values. It is a
  description of the data layout, not the values themselves.
- Each `u32` is an unsigned 32-bit integer (four bytes).
- `original_count` tells the shader how many source vertices to process.
- `max_output_count` is meant to describe output capacity. The entry point
  does not check it, so it currently does not limit the writes.
- `padding1` and `padding2` fill out the structure's size and are not read by
  this shader. The host should provide all four values, for 16 bytes total.

## 2. Connect the shader to GPU buffers

```wgsl
@group(0) @binding(0) var<storage, read> original_scene_mesh_vertices: array<f32>;
@group(0) @binding(1) var<storage, read_write> output_vertices: array<f32>;
@group(0) @binding(2) var<uniform> metadata: ShaderMetadata;
@group(0) @binding(3) var<storage, read_write> velocity_buffer: array<f32>;
```

A **buffer** is a block of memory the GPU can access. The host creates the
buffers and connects each one to a numbered **binding**. `@group(0)` means
these resources belong to bind group zero; the binding number selects a slot
in that group.

- `@binding(0)` is the original positions. `storage, read` means the shader
  can read this storage buffer but cannot write to it.
- `@binding(1)` is the output. `storage, read_write` allows both reading and
  writing, although this shader only writes to it.
- `@binding(2)` is the small shared settings block. `uniform` makes it
  read-only shader input.
- `@binding(3)` stores each particle's velocity. This is read and written on
  every dispatch. The binding is required even if all velocities start at
  zero; the host should bind a zero-filled buffer rather than omit it.
- `array<f32>` is a flat list of 32-bit floats. The position and velocity
  arrays store three floats per particle: `x, y, z`. That is 12 bytes per
  triple. This is a packed-float layout; it is not the same layout as
  `array<vec3<f32>>`, whose elements use a 16-byte stride.

The host must allocate at least `original_count * 3` floats for each of the
three storage buffers. The shader indexes all three using `original_count`;
the `max_output_count` field is not used to protect those writes.

## 3. Read one position from the flat array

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

- `fn readPosition(index: u32) -> vec3<f32>` defines a function that takes an
  unsigned vertex index and returns a three-number vector.
- `let base: u32 = index * 3u;` calculates where that vertex's three floats
  begin. The `u` suffix marks `3` as an unsigned integer.
- Each `base + ...` reads one component from the source buffer: X, then Y,
  then Z. For vertex 2, the indices are 6, 7, and 8.
- `vec3<f32>(...)` combines those three floats into a vector and `return`
  passes it back to the caller.

## 4. Write a three-number vector to the output

```wgsl
fn writePosition(index: u32, position: vec3<f32>) {
    let base: u32 = index * 3u;
    output_vertices[base + 0u] = position.x;
    output_vertices[base + 1u] = position.y;
    output_vertices[base + 2u] = position.z;
}
```

- The function takes a vertex index and the vector to write. It does not
  return a value.
- It calculates the same three-float starting index as `readPosition`.
- The three assignments store the vector's X, Y, and Z values in consecutive
  places in the output buffer.

Despite its name, this helper does not know whether the vector represents a
position or a velocity. It simply writes three numbers. The value passed by
the caller determines what those numbers mean.

## 5. Read and write velocity

```wgsl
fn readVelocity(index: u32) -> vec3<f32> {
    let base: u32 = index * 3u;
    return vec3<f32>(
        velocity_buffer[base + 0u],
        velocity_buffer[base + 1u],
        velocity_buffer[base + 2u]
    );
}

fn writeVelocity(index: u32, v: vec3<f32>) {
    let base: u32 = index * 3u;
    velocity_buffer[base + 0u] = v.x;
    velocity_buffer[base + 1u] = v.y;
    velocity_buffer[base + 2u] = v.z;
}
```

These functions use the same packed three-float layout, but access
`velocity_buffer` instead of the position buffers. `readVelocity` loads
one particle's velocity into a vector. `writeVelocity` stores the updated
vector back into that particle's slot, so a later dispatch can read it.

## 6. Check the capacity helper (it is not used)

```wgsl
fn addVertexSafely(index: u32, position: vec3<f32>) -> bool {
    if (index < metadata.max_output_count) {
        writePosition(index, position);
        return true;
    }
    return false;
}
```

- The function promises to return a `bool`: `true` if it wrote a value,
  otherwise `false`.
- The `if` only writes when the index is below `max_output_count`.
- `writePosition` performs the actual three-float write.
- `return false` means the requested index was outside that limit.

This helper would provide a capacity check if it were called. The `main`
function never calls it, so it currently has no effect on dispatches.

## 7. Start the compute shader

```wgsl
@compute @workgroup_size(64)
fn main(@builtin(global_invocation_id) id: vec3<u32>) {
```

- `@compute` marks `main` as a compute-shader entry point.
- `@workgroup_size(64)` groups invocations into batches of 64 along X.
- `@builtin(global_invocation_id)` asks WebGPU to provide each job's global
  three-dimensional ID. `id.x` is the job's index along X.

The host chooses how many workgroups to dispatch. For 130 vertices it needs
three workgroups along X, with Y and Z set to 1. That starts 192 jobs; the
shader's bounds check below makes the extra 62 jobs stop safely.

## 8. Follow every line in `main`

```wgsl
let i = id.x;

if (i >= metadata.original_count) { return; }

var p = readPosition(i);
let v = readVelocity(i);
let g = vec3<f32>(0.0, -0.0, 0.0);
let dt = 0.0;
let newV = v + g * dt;
let newP = p + newV * dt;
writeVelocity(i, newV);
writePosition(i, newV);
```

1. `let i = id.x;` uses this job's X ID as the vertex number. Each job gets a
   different `i`.
2. `if (i >= metadata.original_count) { return; }` stops jobs that do not
   correspond to a real source vertex. `return` exits this invocation before
   it reads or writes a buffer.
3. `var p = readPosition(i);` loads the source position. `var` allows a
   variable to change later, but `p` is not changed in this shader.
4. `let v = readVelocity(i);` loads the current velocity.
5. `let g = vec3<f32>(0.0, -0.0, 0.0);` defines acceleration. All components
   are zero; `-0.0` is still zero, so there is no gravity.
6. `let dt = 0.0;` sets the simulated time step to zero. No time passes in
   this update.
7. `let newV = v + g * dt;` adds acceleration times time to the old velocity.
   With zero `g` and `dt`, `newV` is just `v`.
8. `let newP = p + newV * dt;` advances the position using the new velocity.
   With zero `dt`, `newP` is just `p`.
9. `writeVelocity(i, newV);` stores the unchanged velocity back in its buffer.
10. `writePosition(i, newV);` stores `newV` in `output_vertices`. This is the
    bug: it should likely pass `newP` if the intended output is position.
    No output position is written by the current shader.

For example, if `p` is `(3, 2, 1)` and `v` is `(0, 0, 0)`, the calculated
`newP` is `(3, 2, 1)`, but the output buffer receives `(0, 0, 0)`.

## 9. What is needed for animation?

The shader reads positions from `original_scene_mesh_vertices` every time.
Changing the final write to `writePosition(i, newP)` would write an updated
position, but the next dispatch would still start from the original mesh.
For motion to accumulate across frames, the host and shader need to use the
previous frame's output positions as the next frame's input, and `dt` must
be greater than zero. The host must also run a separate render pass to draw
the resulting positions.
