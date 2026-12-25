# GPU Particle 3: Gravity, Floor Collision, and Friction

[GPU Particle 2](../gpu_particle_2/CODE_EXPLANATION.md) moves vertices at a
constant velocity. This lesson's [compute shader](./comp.wgsl) adds downward
acceleration and a floor. Each GPU job updates one vertex as if it were a
particle. The shader updates buffers; it does not draw the particles itself.

## 1. Describe the data the shader needs

| Declaration | What it means |
| --- | --- |
| `struct ShaderMetadata` | Defines the layout of the shared settings. Each `u32` field takes four bytes, for 16 bytes total. |
| `original_count` | Number of source vertices to process. |
| `max_output_count` | Intended output capacity. This version never reads it, so it does not limit the writes. |
| `padding1`, `padding2` | Extra fields in the settings layout; neither is read. |

`@group(0)` puts all four buffers in the same **bind group**. The host
application connects each buffer to the numbered slot declared by `@binding`.

| Binding | Shader variable | What the shader does with it |
| --- | --- | --- |
| `0` | `original_scene_mesh_vertices` | Reads starting positions. `var<storage, read>` prevents writing through this binding. |
| `1` | `output_vertices` | Writes the new positions. `var<storage, read_write>` allows both reads and writes, though this shader only writes here. |
| `2` | `metadata` | Reads the shared settings. A `uniform` is read-only in the shader. |
| `3` | `velocity_buffer` | Reads and updates the velocity for each particle. |

The three storage buffers are flat `array<f32>` lists. Every position or
velocity uses three consecutive four-byte floats: X, Y, Z. That's 12 bytes per
particle, not the 16-byte stride of a WGSL `array<vec3<f32>>`. Since the entry
point checks only `original_count`, the host must bind space for at least that
many triples in each of the three buffers.

## 2. Read and write each particle's three numbers

All four helpers start with `let base: u32 = index * 3u;`. This converts a
particle index into a float index; the `u` suffix marks an unsigned integer.
For particle `2`, `base` is `6`, and the components occupy slots `6`, `7`, `8`.

| Helper | What its body does |
| --- | --- |
| `readPosition(index) -> vec3<f32>` | Reads `base + 0u`, `base + 1u`, and `base + 2u` from the source-position buffer. The `vec3<f32>(...)` constructor collects the values in X, Y, Z order, and `return` passes the vector back to the caller. |
| `writePosition(index, position)` | Stores `position.x` at `base + 0u`, `.y` at `base + 1u`, and `.z` at `base + 2u` in `output_vertices`. It has no return value. |
| `readVelocity(index) -> vec3<f32>` | Reads the same three offsets, but from `velocity_buffer`, and returns them as a vector. |
| `writeVelocity(index, v)` | Stores `v.x`, `v.y`, and `v.z` in those same three slots in `velocity_buffer`, so the next dispatch can read the updated velocity. |

## 3. Assign one GPU job to each vertex

```wgsl
@compute @workgroup_size(64)
fn main(@builtin(global_invocation_id) id: vec3<u32>) {
    let i = id.x;
    if (i >= metadata.original_count) { return; }
```

1. `@compute` marks `main` as the entry point. `@workgroup_size(64)` runs
   jobs, called **invocations**, in groups of 64 along X.
2. `@builtin(global_invocation_id)` gives each job its coordinates across
   the whole dispatch. `let i = id.x` uses the X coordinate as the vertex
   index. The host dispatches along X only, with the Y and Z group counts
   left at `1`.
3. If `i` is outside the vertex range, `return` exits before accessing any
   position or velocity data. For 130 vertices, the host launches three
   groups (192 jobs); jobs `130` through `191` exit here.

## 4. Apply gravity, then move the vertex

```wgsl
var p = readPosition(i);
let v = readVelocity(i);
let dt = 0.016;
let g = 9.8;
let newV = vec3<f32>(v.x, v.y - g * dt, v.z);
var newP = p + newV * dt;
```

1. `var p = readPosition(i)` loads the starting position. `var` allows
   reassignment, though this shader doesn't reassign `p`.
2. `let v = readVelocity(i)` loads the current velocity.
3. `let dt = 0.016` advances simulation time by a fixed 16 milliseconds
   per dispatch. This is roughly a frame at 60 FPS, but the shader does not
   measure elapsed time or set the frame rate.
4. `let g = 9.8` sets the magnitude of gravity in position units per second
   squared, assuming velocities are in position units per second.
5. `let newV = ...` keeps X and Z velocity unchanged and subtracts
   `g * dt = 0.1568` from Y velocity. Negative Y is down in this example.
6. `var newP = p + newV * dt` advances the position using the **updated**
   velocity. This order is called *semi-implicit Euler*. `newP` is mutable
   because the next block may correct its Y coordinate.

## 5. Resolve floor contact and store the result

```wgsl
let floorY = -3.0;
if (newP.y < floorY) {
    newP.y = floorY;
    var floorV = vec3<f32>(newV.x, 0.0, newV.z);
    let friction = 0.85;
    floorV.x *= friction; floorV.z *= friction;
    if (abs(floorV.x) < 0.02 && abs(floorV.z) < 0.02) {
        floorV = vec3<f32>(0.0, 0.0, 0.0);
    }
    writeVelocity(i, floorV);
} else { writeVelocity(i, newV); }
writePosition(i, newP);
```

1. `let floorY = -3.0` defines a horizontal floor.
2. `if (newP.y < floorY)` tests the position *after* the movement step.
   The test is strict: a result exactly on the floor takes the `else` branch.
3. `newP.y = floorY` puts the particle back on the floor while keeping
   the X and Z position it already reached during this step.
4. `var floorV = vec3<f32>(newV.x, 0.0, newV.z)` cancels vertical velocity
   instead of bouncing. It keeps both horizontal components for now.
5. `let friction = 0.85` sets a multiplier. The two `*=` assignments
   keep 85% of each horizontal velocity component on every floor contact.
   This reduces subsequent sliding; it does not undo this step's X/Z motion.
6. `abs(...)` checks each horizontal component's magnitude regardless of
   direction. `&&` requires **both** to be below `0.02` before the shader
   sets the whole velocity to zero.
7. `writeVelocity(i, floorV)` saves the collision-adjusted velocity.
   Otherwise, `writeVelocity(i, newV)` saves the velocity from the gravity
   step without any floor adjustment.
8. `writePosition(i, newP)` runs after either branch and stores the final
   position, including the floor correction if one was needed.

For example, start at `(0, -2.99, 0)` with velocity `(1, -1, 0)`.
Gravity changes the Y velocity to `-1.1568`, so the candidate position is
approximately `(0.016, -3.0085, 0)`. It crosses the floor. The shader writes
position `(0.016, -3, 0)` and velocity `(0.85, 0, 0)`.

## 6. Run another step

The `TODO` comments for Euler integration and floor contact refer to code that
already runs. The two pass-through writes at the end are commented out and
have no effect.

The shader reads positions from binding `0` and writes them to binding `1`.
If binding `0` always points to the original mesh, every dispatch starts
from those original positions even though the velocity buffer carries its
updates forward. For ongoing movement, the host can alternate two position
buffers so the previous output becomes the next input. A separate render pass
can then draw the updated positions.
