// Vulkan counterpart of direct/alpha-bounds.comp. Naga's GLSL frontend
// does not expose atomicMin/Max. Each workgroup merges its local bounds.
struct Params { dimensions: vec4<f32> }
@group(0) @binding(0) var<uniform> u: Params;
@group(0) @binding(1) var source: texture_2d<f32>;
@group(0) @binding(2) var<storage, read_write> bounds: array<atomic<u32>, 4>;
var<workgroup> loX: atomic<u32>;
var<workgroup> loY: atomic<u32>;
var<workgroup> hiX: atomic<u32>;
var<workgroup> hiY: atomic<u32>;
@compute @workgroup_size(8,8)
fn main(@builtin(global_invocation_id) pos: vec3<u32>, @builtin(local_invocation_index) i:u32) {
    let size = vec2<u32>(u.dimensions.zw);
    if i == 0u {
        atomicStore(&loX,size.x);
        atomicStore(&loY,size.y);
    }
    workgroupBarrier();
    if all(pos.xy < size) && textureLoad(source,pos.xy,0).a > 0.0 {
        atomicMin(&loX,pos.x);
        atomicMin(&loY,pos.y);
        atomicMax(&hiX,pos.x);
        atomicMax(&hiY,pos.y);
    }
    workgroupBarrier();
    if i == 0u && atomicLoad(&loX) <= atomicLoad(&hiX) && atomicLoad(&loY) <= atomicLoad(&hiY) {
        atomicMin(&bounds[0],atomicLoad(&loX));
        atomicMin(&bounds[1],atomicLoad(&loY));
        atomicMax(&bounds[2],atomicLoad(&hiX));
        atomicMax(&bounds[3],atomicLoad(&hiY));
    }
}
