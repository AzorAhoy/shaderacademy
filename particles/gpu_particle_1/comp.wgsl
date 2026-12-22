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

// Helper: write position if index is within max_output_count
fn addVertexSafely(index: u32, position: vec3<f32>) -> bool {
    if (index < metadata.max_output_count) {
        writePosition(index, position);
        return true;
    }
    return false;
}

@compute @workgroup_size(64)
fn main(@builtin(global_invocation_id) id: vec3<u32>) {
    let i = id.x;
    
    // Only process valid original vertices
    if (i >= metadata.original_count) { return; }
    
    // Pass-through by default
    var p = readPosition(i);
    // If velocity buffer is bound, integrate a tiny gravity step for demo
    // Note: If not bound, these reads may be zeros (initialized by controller)
    let v = readVelocity(i);
    let g = vec3<f32>(0.0, -0.0, 0.0); // disabled for now (set to >0.0 later)
    let dt = 0.0; // disabled for now
    let newV = v + g * dt;
    let newP = p + newV * dt;
    writeVelocity(i, newV);
    writePosition(i, newV); // TODO: use newly calculated velocity 'newV'
}
