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
    
    // Only process valid original vertices
    if (i >= metadata.original_count) { return; }
    
    // Move along velocity direction: simple Euler step
    var p = readPosition(i);
    let v = readVelocity(i);
    let dt = 0.016; // ~60 FPS
    let newV = v;   // keep velocity constant for now
    // TODO: compute the next position using the velocity and dt. newP should equal current position plus velocity times dt
    let newP = p + dt * newV;
    writeVelocity(i, newV);
    writePosition(i, newP);
}


