# GPU Particle 1: Your First WebGPU Compute Shader

Think of each vertex in the original mesh as the starting point for one
particle. The [compute shader](./comp.wgsl) gives the GPU a small job for each
vertex: read its position and velocity, calculate an update, and store the
result.

**WebGPU** is the API the host application uses to give the GPU work.
**WGSL** is the language the shader is written in. A **compute shader**
processes data without drawing anything; a separate render pass would be
needed to see the particles on screen.

**What you'll get from this version:** The shader writes each particle's
existing velocity to its output, not its position. It doesn't move the
particles yet. The example below shows why.

## 1. Give the shader its data

A **buffer** is a block of memory the GPU can use. The host creates the
buffers and attaches them to numbered slots called **bindings**. This shader
expects all four slots in bind group `0`:

| Slot | Shader name | What it holds |
| --- | --- | --- |
| 0 | `original_scene_mesh_vertices` | Starting positions; the shader only reads them |
| 1 | `output_vertices` | Results; currently receives velocities |
| 2 | `metadata` | Settings shared by all jobs, including how many vertices to process |
| 3 | `velocity_buffer` | Current velocities; the shader reads and writes them |

Positions and velocities are stored as three numbers each, in `x, y, z`
order. The shader sees a flat array: `[x0, y0, z0, x1, y1, z1, ...]`.
Indices start at zero, so vertex `2` starts at array index `2 * 3 = 6`.
That's why helpers such as `readPosition` multiply the vertex index by three.
The velocity buffer is required even if every particle starts at rest. In
that case, give it zeroes.

## 2. Start one job per vertex

Starting the shader is called a **dispatch**. One run of `main` is an
**invocation**, or one job. `@workgroup_size(64)` tells the GPU to launch
these jobs in batches of 64, called workgroups.

Each job uses `global_invocation_id.x` as its vertex index. For 130 vertices,
the host dispatches three workgroups along X (with Y and Z left at `1`).
That launches 192 jobs, numbered `0` through `191`. Jobs `130` and higher
hit `if (i >= metadata.original_count) { return; }` and stop before touching
any vertex data. In general, round the vertex count divided by 64 up to a
whole number to get the X workgroup count.

## 3. Follow one particle through the update

```wgsl
let newV = v + g * dt;
let newP = p + newV * dt;
writeVelocity(i, newV);
writePosition(i, newV);
```

`p` is where the particle is, `v` is how fast and in which direction it's
moving, `g` is acceleration from gravity, and `dt` is the amount of time to
advance. The first line updates the velocity; the second uses that updated
velocity to calculate the next position.

Try a particle at `(3, 2, 1)` with velocity `(0, 0, 0)`:

1. The shader sets both `g` and `dt` to zero, so `newV` is still `(0, 0, 0)`.
2. No time passes, so `newP` is still `(3, 2, 1)`.
3. The last line passes `newV`, not `newP`, to `writePosition`. The output
   therefore contains `(0, 0, 0)` even though the calculated position is
   `(3, 2, 1)`.

For continuous motion, each step would need a nonzero `dt`, would have to
store `newP`, and would need to read that result as the starting position of
the next step. Currently, the shader reads the original mesh every time.
Velocity can carry over when the host reuses the velocity buffer.

## Buffer details for wiring up the shader

- Each `f32` (32-bit floating-point number) takes four bytes, so the flat
  arrays use 12 bytes per position or velocity. WGSL's `array<vec3<f32>>`
  uses 16 bytes between elements because of alignment, so it is not a
  drop-in substitute for this layout.
- The `metadata` buffer holds four `u32` (32-bit unsigned integer) values in
  order: `original_count`, `max_output_count`, `padding1`, and `padding2`.
  Reserve 16 bytes even though the shader doesn't read the padding.
- `max_output_count` only appears in the unused `addVertexSafely` helper.
  It does not cap the actual writes. The host must provide space for at
  least `original_count` triples in each of the three data buffers.
