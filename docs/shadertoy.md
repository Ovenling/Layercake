# ShaderToy Image shaders

Paste the **Image** tab's GLSL into `code` unchanged. Layercake adds the
`main()` wrapper, compiles it with Naga and renders it as a Shader
node.

```lua
scene:shadertoy {
  width = 1280, height = 720,
  code = [=[
void mainImage(out vec4 fragColor, in vec2 fragCoord)
{
    vec2 uv = fragCoord / iResolution.xy;
    fragColor = vec4(uv, 0.5 + 0.5 * sin(iTime), 1.0);
}
]=],
}
```

To keep GLSL in separate files, use `code_file` for the Image tab and
`common_file` for the Common tab:

```lua
scene:shadertoy {
  width = 1280, height = 720,
  code_file = "shaders/image.glsl",
  common_file = "shaders/common.glsl",
}
```

File paths are relative to the composition's `.lua` file, or can be absolute.
`code` and `code_file` are alternatives; exactly one is required. Common code
is optional; use either `common` or `common_file` when needed. Inline and file
inputs can be mixed, such as `code_file` with inline `common`. Both files must
contain UTF-8 GLSL without a `#version` line. The Image file must define
`mainImage`. Preview watches
referenced GLSL files and reloads when they change.

## Lua-driven parameters

Declare named uniforms with initial values when creating the node, then update
them from a frame callback. The shader reads them through `iParams`:

```lua
local effect = scene:shadertoy {
  width = 1280, height = 720,
  code_file = "shaders/image.glsl",
  uniforms = {speed = 1.0, tint = {0.2, 0.6, 1.0}},
}
return function(ctx)
  effect:set {uniforms = {speed = 1.0 + 0.5 * math.sin(ctx.time)}}
end
```

```glsl
void mainImage(out vec4 fragColor, in vec2 fragCoord)
{
    float wave = 0.5 + 0.5 * sin(iTime * iParams.speed);
    fragColor = vec4(iParams.tint * wave, 1.0);
}
```

The initial values determine the GLSL types: Lua numbers become `float`,
booleans become `bool`, numeric arrays of length 2–4 become `vec2`–`vec4`,
and `#RRGGBB` colors become `vec3`. Names must be GLSL identifiers and cannot
use built-in uniform names. Updates may supply only the values that changed;
other declared values are retained. The types and names stay fixed for the
node's lifetime, while values can change every frame without recompilation.
Use `mouse` and `date` for the existing ShaderToy inputs rather than declaring
them as custom uniforms.

The Shader node can be positioned, animated, masked, and blended like any
other scene element. `iResolution` uses its own width and height. `iTime`,
`iFrame`, `iTimeDelta`, and `iFrameRate` follow the composition's frame clock,
including seeks and export. `iMouse` defaults to zero; pass
`mouse = {120, 60, 120, 60}` to set it. `iDate` defaults to a deterministic epoch date;
pass `date = {year, month, day, seconds}` to override it. `iSampleRate` is
44,100 Hz. Code from the **Common** tab can be pasted separately as
`common = [=[...]=]`.

For image inputs, set `channels` to up to four local image paths. Lua index 1
maps to `iChannel0`, index 2 to `iChannel1`, and so on. The paths can also be
declared composition assets. The shader receives `iChannelResolution` and
`iChannelTime`. If `iChannel0` has no path, children added to the Shader node
provide its image input:

```lua
local effect = scene:shadertoy {
  width = 640, height = 360,
  channels = {[2] = "./noise.png"},
  code = [=[
void mainImage(out vec4 fragColor, in vec2 fragCoord)
{
    vec2 uv = fragCoord / iResolution.xy;
    fragColor = texture(iChannel0, uv) * texture(iChannel1, uv * 2.0);
}
]=],
}
effect:image {src = "./photo.png", width = 640, height = 360}
```

ShaderToy's Buffer A–D feedback, cubemap/video/audio/keyboard channels, and
Sound/VR passes need different renderer resources and are not available through
this Image shader API. GLSL copied from ShaderToy may also use features that
are unavailable in Vulkan or desktop OpenGL. Compilation errors are reported
with the pasted source line numbers. Shader nodes require a GPU backend for
visible output.
