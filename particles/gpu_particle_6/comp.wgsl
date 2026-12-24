// Metadata structure for shader configuration
struct ShaderMetadata {
    original_count: u32,      // Number of original vertices
    max_output_count: u32,    // Maximum number of output vertices allowed
    padding1: u32,            // Padding for alignment
    padding2: u32,            // Padding for alignment
}

// Use tightly packed float arrays (stride = 12 bytes per vertex)
@group(0) @binding(0) var<storage, read> original_scene_mesh_vertices: array<f32>;
@group(0) @binding(1) var<storage, read_write> output_vertices: array<f32>;
@group(0) @binding(2) var<uniform> metadata: ShaderMetadata;
@group(0) @binding(3) var<storage, read_write> velocity_buffer: array<f32>;

// Helper: read tightly packed vec3 position (stride 12 bytes)
fn readPosition(index: u32) -> vec3<f32> {
    let base: u32 = index * 3u;
    return vec3<f32>(
        original_scene_mesh_vertices[base + 0u],
        original_scene_mesh_vertices[base + 1u],
        original_scene_mesh_vertices[base + 2u]
    );
}

// Helper: write tightly packed vec3 position
fn writePosition(index: u32, position: vec3<f32>) {
    let base: u32 = index * 3u;
    output_vertices[base + 0u] = position.x;
    output_vertices[base + 1u] = position.y;
    output_vertices[base + 2u] = position.z;
}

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

@compute @workgroup_size(64)
fn main(@builtin(global_invocation_id) id: vec3<u32>) {
    let i = id.x;
    if (i >= metadata.original_count) { return; }
    
    var p = readPosition(i);
    let v0 = readVelocity(i);
    let dt = 0.016; // ~60 FPS

    // The 2 centers of gravity:
    let center1 = vec3<f32>(3.0, 3.0, 0.0);
    let center2 = vec3<f32>(-3.0, 0.0, 1.0);
    
    // The forces coefficients:
    let k1 = 5.0;
    let k2 = 10.0;

    let eps = 0.01;
    //TODO: Compute the gravity forces, which are inversely proportional to the square of the distance.
    //TODO: Add `+ eps` in the denominator to make sure you don't divide by 0 at the center:
    let d1 = center1 - p;
    let d2 = center2 - p;
    let r1 = length(d1);
    let r2 = length(d2);
    let dir1 = normalize(d1);
    let dir2 = normalize(d2);

    let force1 = k1 / ((r1 * r1) + eps) * dir1;
    let force2 = k2 / ((r2 * r2) + eps) * dir2;

    //TODO: Change newV:
    var newV = v0 + (force1 + force2) * dt;

    // Clamp the max speed:
    let vmax : f32 = 11.0;
    let speed = length(newV);
    if (speed > vmax) {
        newV *= vmax / speed;
    }
    
    //TODO: Change newP:
    var newP = p + newV * dt;

    // handle floor collision + simple friction/settling
    let floorY = -3.0;
    var outV = newV;

    // sphere boundary: keep particles inside radius R around common center c
    let c = vec3<f32>(0.0, 0.0, 0.0);
    let R = 8.0;
    let toC = newP - c;
    let dist = length(toC);
    if (dist > R) {
        let n = normalize(toC);
        // project position back onto sphere surface
        newP = c + n * R;
        // remove outward component of velocity and add tangential damping
        outV = outV - dot(outV, n) * n;
        outV *= 0.9;
    }

    writeVelocity(i, outV);
    writePosition(i, newP);
}
