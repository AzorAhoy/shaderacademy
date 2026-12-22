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
    let g = 3.0; // Smaller gravity
    
    //TODO: integrate velocity with gravity
    let newV = vec3<f32>(v0.x, v0.y - g * dt, v0.z);
    
    //TODO: integrate position
    var newP = p + newV * dt;

    // handle floor collision + simple friction/settling
    let floorY = -3.0;
    var outV = newV;
    if (newP.y < floorY) {
        newP.y = floorY;
        // stop vertical motion on floor
        outV = vec3<f32>(newV.x, 0.0, newV.z);
        // apply horizontal damping to simulate friction and settling
        let friction = 0.85;
        outV.x *= friction;
        outV.z *= friction;
        // if very slow, stop completely
        if (abs(outV.x) < 0.02 && abs(outV.z) < 0.02) {
            outV.x = 0.0;
            outV.z = 0.0;
        }
    }

    //TODO: sphere boundary: keep particles inside radius 8.0 with center in (0,0,0)
    let c = vec3(0.0, 0.0, 0.0);
    let R = 8.0;
    let toC = newP - c;
    if (length(toC) > R) {
        let n = normalize(toC); 
        newP = c + n * R;
        outV = outV - dot(outV, n) * n; 
        outV *= 0.9;
    }


    writeVelocity(i, outV);
    writePosition(i, newP);
}



