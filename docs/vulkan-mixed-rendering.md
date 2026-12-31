# Mixing 2D, 3D and video on the GPU

The [Rust renderer](../src/engine/src/paint/renderer/hardware.rs) composes an
ordered list of layers. A viewport, an image, a path and a group with an
effect can all contribute pixels to a single frame. Vulkan and desktop OpenGL
consume the same [batch description](../src/engine/src/gpu/batch.rs).

## Drawing order

An ordinary source-over draw can be appended to the active canvas. When
a shader needs a group's pixels, the renderer finishes that group in a
separate texture. A non-normal blend reads the current background and its
isolated source. A track matte can read another layer without displaying
the matte itself. The [capture planner](../src/engine/src/scene/capture.rs)
resolves references before drawing begins.

A job can refer to any earlier output by index. The Vulkan recorder rejects
forward references. A draw can also sample uploaded pixels, for example
shaped text, a decoded bitmap or an effect evaluated on the CPU. Texture
reuse requires matching dimensions, format and source content. Offscreen
draws use premultiplied color. Motion blur accumulates samples in a
half-float target before the final resolve.

The [3D pass](../src/engine/src/world/trace.frag) traces a camera ray for
each subpixel sample. It uses mesh bounds, material textures, lights and
an optional environment map. Its output already accounts for depth and
transparency. The 2D compositor samples that texture in layer order, so
foreground controls and titles stay above the viewport.

## Device and transfer boundaries

- Vulkan allocates images and buffers for the batch, records uploads,
  compute work and drawing, then submits commands to a graphics and compute
  queue. [The recorder](../src/engine/src/gpu/vulkan.rs) owns the resources
  until the submission completes.
- [OpenGL](../src/engine/src/gpu/opengl.rs) uses an offscreen framebuffer.
  Linux creates a desktop context through EGL. Windows obtains a context
  from the display driver through WGL. A visible editor window is unnecessary.
- [Vulkan video inputs](../src/engine/src/gpu/vulkan/input.rs) use
  libplacebo for color conversion. The recorder locks each distinct
  source frame once per submission and waits on its timeline semaphore.
  The vertex transform handles scaling, mirroring and quarter turns.
  Other rotations and CPU effects can require a transfer.
- Preview, PNG output and CPU encoders request pixels from the finished
  target. The [transfer queue](../src/engine/src/gpu/readback.rs)
  keeps frame metadata in submission order. Vulkan reuses each slot after
  its fence signals. OpenGL queues transfers into pixel pack buffers and
  reads them back when the output thread needs the corresponding frames.
- Direct Vulkan H.264 export uses FFmpeg's device, frame pool and queue
  locks. The [conversion shader](../src/engine/src/gpu/nv12.comp) writes
  limited-range BT.709 luma and 2 × 2 chroma samples into a device buffer.
  The [video submission](../src/engine/src/gpu/vulkan/video.rs) copies the
  planes into the encoder image, waits on its previous timeline value and
  signals the next value. If compute conversion cannot start, libplacebo
  can convert the RGBA device image. Both paths keep the completed
  composition on the device.

## Checking a build

Configure with `-DLAYERCAKE_ENABLE_GPU_TESTS=ON`. The device suite checks
paths, masks, effects, transitions and 3D output. The video suite also needs
a device and FFmpeg build supporting Vulkan H.264 decode, `h264_vulkan`
and the libplacebo filter. Run the two suites with

```sh
devenv shell -- ctest --test-dir build-native -L gpu --output-on-failure
```

For a mixed workload, render [the example viewport](3d-scenes.md#running-the-example)
with `--profile`. Compare the scene at a fixed frame in Preview, a PNG and the
decoded movie. Allow for video quantization and chroma subsampling. Check
frame count, timestamps and the conversion count separately for held frames.
