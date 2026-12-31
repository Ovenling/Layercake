# Temporal motion blur

Temporal blur averages multiple animation samples within each output frame. It
captures rotation, curved motion, deformation, scale and appearance changes;
it is separate from the existing directional image-blur effect.

Enable **global temporal motion blur** in Preview's Export dialog, then choose samples
and shutter angle. It is off by default. Interactive Preview remains unblurred;
the exported result uses the requested shutter.

For CLI video, image sequences or a single image, add:

```sh
--motion-blur-samples 8 --shutter-angle 180
```

Sample count ranges from 1 to 64; 1 disables the effect. The shutter angle ranges
from 0 to 360 degrees, default 180. Zero also disables it. A 180-degree shutter
covers half a frame interval; 360 covers a full frame. Samples are evenly spaced
at bin midpoints around the output frame's timestamp. Samples outside the
composition are clamped to its first/last frame. Export range boundaries do not
change the shutter; they match that segment of the full render.

Lua `ctx.frame` and `ctx.time` receive fractional sample times. Write animation as
a deterministic function of time, including when time moves backward. Code that
rounds frame numbers or indexes an array with `ctx.frame` needs to handle fractions
explicitly. Geometry, 3D model animation and shader frame/time uniforms are sampled
at those times. Video samples use the corresponding source timestamp, limited by
the source video's own frame rate. Audio is rendered once at normal timing.

Samples are averaged in linear light with premultiplied alpha. GPU-resident Vulkan
H.264 export accumulates samples in an RGBA32F GPU texture and resolves directly
into the encoder's image. There are no sample readbacks or CPU image conversions.
Automatic encoding chooses this path when available;
`--hardware-encoder h264_vulkan` requires it explicitly. If GPU initialization fails in automatic
mode, export falls back to CPU images.

Opaque Vulkan exports to CPU images, including image sequences, parallel
workers and `--hardware-encoder none`, can also accumulate on the GPU. They
read back the resolved image once per output frame. Transparent exports use
CPU accumulation to preserve color precision at low alpha. Other render
backends or devices unable to initialize the GPU accumulator also use the CPU.
Set `LAYERCAKE_DISABLE_GPU_TEMPORAL_READBACK=1` to compare CPU accumulation
of the same Vulkan samples. With `--profile`, `gpuAccumulatedSamples` reports
the number of samples combined on the GPU for this frame and
`textureReadbacks` counts texture readbacks since the renderer started.

Each sample costs a full scene render on either path. Higher sample counts
trade speed for smoother blur. The GPU accumulator uses 16 bytes per pixel of
additional device memory per renderer.
Still-frame reuse is disabled while temporal blur is active, since a shutter can
cross a still-range boundary. More CPU workers multiply image-buffer memory use.

## Individual elements and groups

Keep global blur off and opt in at the node definition:

```lua
local moving = scene:rectangle {
    width = 120, height = 40, fill = "#6fe0bd",
    motion_blur = true,
}
local group = scene:group { motion_blur = true }
group:ellipse { width = 40, height = 40, fill = "#ffffff" }
group:text { text = "Keep me sharp", motion_blur = false }
```

Omitted values inherit the enclosing group's setting, then the global setting.
An explicit `false` keeps that element/subtree sharp, including inherited motion
from its ancestors. A nested `true` can opt back in. Define these settings during
`setup`; they are configuration, not animated properties. Built-in Shader,
Boolean and Scene3D nodes are atomic: set the property on that node/viewport or
its enclosing 2D group, rather than on its internal nodes.

With no sample-count option, an opted-in element automatically enables **8 samples**,
using the shared shutter angle (180° by default). Unselected elements remain at
the exact output-frame time, including their clipping, opacity, geometry and
shader/video clocks. The complete scene is composited at every shutter sample,
so overlapping sharp elements still correctly occlude blurred elements.

To change quality while keeping global blur off:

```sh
--motion-blur-scope selected --motion-blur-samples 64 --shutter-angle 180
```

The default scope is `all`: explicitly requesting more than one sample globally
blurs everything except nodes with `motion_blur = false`. An explicit
`--motion-blur-samples 1` or `--shutter-angle 0` disables both global and local
blur. All enabled elements share the sample count and shutter angle.

Preview's unchecked global blur option leaves node opt-ins active at their default
8 samples; checking it enables global blur. Interactive playback remains unblurred.
Local blur uses the same GPU accumulation and CPU fallback as global blur. It
still renders complete scene samples, so selecting fewer objects is not a promise
of proportionally lower render cost.
