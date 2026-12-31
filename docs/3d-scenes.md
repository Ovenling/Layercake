# 3D scenes

Create an `add.three_d:scene` viewport inside a Lua composition. The Rust
engine sends the camera, mesh hierarchy and lights to a GPU shader. Preview
and export draw the viewport into the same composition as the 2D layers.
Use Vulkan or desktop OpenGL. The software backend rejects 3D viewports.

```lua
return Layercake.composition {
  setup = function(scene)
    local world = scene.add.three_d:scene {
      width = 960, height = 540, background = '#172034',
    }
    world.add.three_d:camera {position = {350, 220, 600}, look_at = {0, 0, 0}, fov = 45}
    world.add.three_d:light {
      kind = 'directional', rotation = {-40, -35, 0},
      intensity = 1.4, ambient = '#303040', shadows = true,
    }
    local group = world.add.three_d:group {position = {0, 0, 0}}
    local cube = group.add.three_d:mesh {
      geometry = 'box', scale = 1.4,
      material = {color = '#ff9866', roughness = 0.3, metalness = 0.2},
    }
    scene.add:text {x = 28, y = 22, text = 'Native 3D', font_size = 30, color = 'white'}
    return function(ctx)
      group:set {rotation = {0, ctx.time * 30, 0}}
      cube:set {position = {0, 30 * math.sin(ctx.time), 0}}
    end
  end,
}
```

Inside the viewport, use `world.add.three_d:group`, `:mesh`, `:model`, `:camera`,
`:light` and `:sequence`. `world.add.three_d:names()` lists those constructors.
3D sequences keep their own local clock; use `stage.add.three_d` in their setup.

Create nodes once in `setup`, then update their properties with `:set` using
`ctx.time` (seconds), `ctx.frame`, and `Layercake.animation` helpers. Derive state
from the requested time rather than accumulating changes: Preview can seek in
either direction. `:set` replaces an entire supplied vector or material table;
it does not merge nested tables. Nodes also support `:show(false)` / `:show(true)`.

## Viewports and coordinates

`scene.add.three_d:scene` accepts `width`, `height`, `background`, and `transparent` (default
false). Set width and height to your intended viewport size; the defaults are
1920 × 1080. It also accepts ordinary 2D positioning, scaling, rotation, opacity,
and ordering. Multiple viewports and ordinary 2D layers may coexist.

The offscreen 3D texture follows the viewport's transformed output size, so
scaling a 3D viewport up does not enlarge a low-resolution image. Nonuniform
2D scaling preserves the camera's original aspect ratio. Set `supersampling = 2`
for twice the resolution on each axis before compositing; this improves fine
geometry and specular edges. The default is 1 and the
supported range is 1–4. Larger values cost more GPU time and memory. Texture
sizes are limited to 8192 pixels per axis with a uniform scale cap.

Set `light_probe = 'assets/studio.hdr'` to illuminate PBR materials with a local
panoramic environment image. HDR studio maps provide broad reflections on metal
and coated glass; the environment does not replace the viewport background.
Paths resolve relative to the composition. `probe_exposure` controls its strength
(default 1, range 0–100); 0 disables environment illumination. Direct lights can
be combined with the probe. Missing files and invalid exposure values report a
3D resource/configuration error.

Inside a viewport, coordinates are in 3D world units: +X is right, +Y is up, and
cameras face local −Z. `position`, `rotation`, and `scale` accept `{x,y,z}` arrays
or `{x=..., y=..., z=...}` tables. Rotation uses Euler angles in degrees. Scale
also accepts a single number for uniform scaling. Defaults are zero position and
rotation, unit scale, `opacity=1`, and `visible=true`.

`world.add.three_d:group { ... }` creates a 3D transform group. Transforms are relative to the
parent and apply to descendants. Meshes, models, lights, and cameras can also
have 3D children. 2D nodes belong outside the viewport; mixing them into the 3D
hierarchy reports an error.

## Post-processing before video encoding

Create the viewport inside a [ShaderToy Image shader](shadertoy.md) to process
the rendered scene on the GPU. Leave channel 1 unset in Lua so the shader's
children supply `iChannel0`. The shader output is part of the composition, so
export can encode the finished frames directly. This also works in Preview.

```lua
local post = scene:shadertoy {
  width = 960, height = 540,
  code = [=[
void mainImage(out vec4 color, in vec2 coord) {
    vec2 uv = coord / iResolution.xy;
    uv.y = 1.0 - uv.y;
    color = texture(iChannel0, uv);
    vec2 p = uv - 0.5;
    color.rgb *= 1.0 - 0.65 * dot(p, p);
}
]=],
}
local world = post.add.three_d:scene {width = 960, height = 540}
world.add.three_d:mesh {geometry = 'box', rotation = {20, 30, 0}}
```

The Y flip converts ShaderToy's bottom-left coordinates to the captured
layer's top-left coordinates. Add titles or other overlays to the parent
scene after the shader to keep them outside the vignette. Blend modes and
effects can act on the finished viewport. Put the viewport inside a 2D mask
group to clip its output.

## Cameras

`world.add.three_d:camera` accepts:

| Property | Behavior |
| --- | --- |
| `projection` | `'perspective'` (default) or `'orthographic'`. |
| `position`, `rotation` | Camera transform relative to its parent. |
| `look_at` | Target in the parent's coordinate system; overrides rotation. |
| `fov` | Perspective vertical field of view in degrees, default 45. |
| `near`, `far` | Positive clipping distances, default 1 and 10000; far must exceed near. |
| `zoom` | Positive orthographic magnification, default 1. |
| `active` | Select this camera; at most one may be active. |

The first camera is used unless another has `active=true`. Animate `active` to
cut between cameras. If there are no cameras, one is supplied at `{0,0,600}`
looking toward the origin.

## Meshes and materials

`world.add.three_d:mesh {geometry='box', material={...}}` supports `box`, `sphere`, `cylinder`,
`cone`, and `plane`. The built-in shapes have a nominal size of 100 world units;
the plane lies in XY. Scale a plane and rotate it by `{-90,0,0}` for a floor.
Meshes accept `cast_shadow` and `receive_shadow`, both true by default.

Material settings are inline at the mesh:

| Property | Behavior |
| --- | --- |
| `color` | Base color, default `'#cccccc'`. |
| `metalness`, `roughness` | Values from 0 to 1, default 0 and 0.5. |
| `opacity` | Value from 0 to 1, default 1. |
| `emissive` | RGB intensity vector, default `{0,0,0}`. |
| `unlit` | Ignore scene lights, default false. |
| `double_sided` | Render both faces, default false. |
| `texture` | Base-color image path. |
| `normal_map`, `roughness_map`, `metalness_map` | Optional image paths for PBR maps. |

Paths resolve relative to the composition file. Keep model files and their
referenced textures/buffers together. Missing resources and malformed models
produce render errors.

## Imported models

```lua
local model = world.add.three_d:model {src = 'assets/product.glb', scale = 100}
-- In the frame callback:
model:set {rotation = {0, ctx.time * 45, 0}}
```

The Rust importer reads geometry and materials from OBJ, glTF 2 (`.gltf`)
and binary glTF (`.glb`) files. Unit size depends on the
asset. Position, rotate, scale, fade, hide, and parent imported models just like
built-in meshes. OBJ diffuse colors use display RGB. An OBJ without a
material defaults to neutral gray (`#999999`). glTF materials use their
metallic-roughness parameters and linear base color factors.

Each renderer uses a 512 MiB cache for 3D resources. The estimate covers
expanded triangles and spatial indices, texture pixels, skin and morph data,
and animation tracks. A texture can count both as a standalone image and
as part of a model that retains it. The renderer evicts the least recently
used resources first and loads oversized assets without caching them.
The `scene3dCacheBytes` field in `--profile` reports estimated retained
bytes. Temporary buffers and active GPU submissions are separate.

Imported models accept `cast_shadow` and `receive_shadow` (both default to
`true`). These apply to all meshes in the asset. Separately authored children
keep their own flags. For example, set both to `false` on emissive dust to
keep it out of the shadow pass.

### Embedded clips and skeletal animation

glTF/GLB models support embedded transform, skeletal, and morph-weight clips:

```lua
local character = world.add.three_d:model {src = 'assets/character.glb'}
-- In the frame callback:
character:set {
  animation = {clip = 'Walk', time = ctx.time, loop = true},
}
```

`clip` is the exact embedded clip name or a **1-based** index (default 1).
`time` is a finite number in seconds (default 0). `loop` defaults to false, which
clamps time to the clip endpoints; true wraps time, including negative time.
Playback speed and offsets are explicit: use `time = ctx.time * 2 + 0.5`, for
example. No wall clock advances the model, so reverse seeks and repeated frames
produce the same pose. Changing `clip` restores unaffected properties to their
rest values before applying the new clip. Set `animation=false` or unset the
property to restore the rest pose entirely.

Linear, step, and cubic-spline tracks follow glTF interpolation rules. Linear
rotation tracks use quaternion interpolation; cubic rotations are normalized.
Sparse animation accessors and normalized integer rotation/weight outputs are
supported. Missing optional inverse bind matrices use glTF's identity default.
Unknown names report available clips; invalid indices, times, and animation
data report errors instead of silently playing another clip.

One clip plays per model instance. Cross-fading, additive mixing, retargeting,
and animation-pointer extensions are not currently exposed. OBJ has no embedded
clip playback. At each requested time the [model loader](../src/engine/src/world/model.rs)
samples the original glTF keyframes, applies morph targets and skinning to
the rest geometry, and prepares the triangles for the GPU. Instances that
share a model can play different clips.

## Lights

`world.add.three_d:light` accepts `kind='directional'` (default), `'point'`, or `'spot'`, plus
the common transforms. Set `color` (default white), `intensity` (default 1),
`ambient` (default black), and `shadows` (default false). `shadow_strength` ranges
from 0 to 100 and defaults to 75. Spotlights accept `angle` (default 45 degrees)
and `inner_angle` (default 30), which must not exceed the outer angle.

The point and spot light attenuation is `1 / (1 + (distance / 100)^2)`.
On the central axis, a light at 100 scene units contributes half its
unattenuated intensity. A directional light does not attenuate with distance.
Fully metallic surfaces reflect light without a diffuse ambient component.

For each shadow-casting light the renderer traces a ray from the receiving
surface toward the light. The test uses the same mesh hierarchy as the
camera rays and respects the object’s `cast_shadow` and `receive_shadow`
settings. For point and spot lights, an object beyond the light cannot
occlude it.

If no lights are authored, a directional light with a small ambient contribution
is supplied. Add a light explicitly to take control of scene lighting.

## Running the example

From the project development shell:

```sh
layercake-preview tests/fixtures/lua/scene3d.lua --width 960 --height 540 --duration 240
layercake-render --lua tests/fixtures/lua/scene3d.lua --width 960 --height 540 \
  --fps 60 --duration 240 --frames 0:239 --workers 1 --backend vulkan \
  --encoder native --hardware-encoder h264_vulkan --video-output renders/scene3d.mp4
```

For an uninstalled build, use the executables in your CMake build directory.
The GPU encoder receives composited 3D frames directly, without CPU readback.
PNG output necessarily reads the resulting image back to save it.

A viewport produces a texture with optional transparency. Other 2D layers,
custom shaders and blend passes use this texture like any other GPU source.
Keep the scene’s 3D geometry inside its viewport.

Use `-DLAYERCAKE_ENABLE_GPU_TESTS=ON` when configuring CMake to exercise
model imports, camera projection, lighting, compositing and GPU video export.
See [the build instructions](../README.md#build-and-test) for the encoder option.

### Reflective surfaces in motion

`specular_aa = true` adjusts roughness according to local normal variation and
the size of a pixel on the surface. It can reduce sparkling on polished curved
details. The default is `false`.

Both antialiasing modes shade four samples per pixel. The default `"msaa"`
uses a rotated pattern. The `"ssaa"` setting uses a regular 2 × 2 grid.
Increasing `supersampling` also increases the viewport texture resolution
before 2D compositing. For example, a 900 × 500 viewport at 100% scale with
`supersampling = 2` renders to 1800 × 1000. The longest side is capped
at 8192 pixels for `"msaa"` and 4096 for `"ssaa"`.

Sampling depends only on the current frame, so seeking directly to a frame
and playing forward to it produce the same pose and sample pattern.
