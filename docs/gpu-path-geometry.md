# GPU path geometry

The [geometry module](../src/engine/src/geometry) represents a path as
moves, lines and cubic Béziers. Both renderers use the same path for
layout, sampling, trims, hit geometry and drawing. Software paint uses
tiny-skia and a signed-area rasterizer. Vulkan and desktop OpenGL share
the [vector shader](../src/engine/src/gpu/vector.frag).

## Preparing a draw

1. Resolve the requested shape, trim, direction and transform. A separate
   move starts a new contour. An open stroke ends at its last point even
   when the fill closes the contour.
2. Construct the stroke outline with its width, dash pattern, caps and
   joins. Transform both the filled path and the outline into output pixels.
3. Resolve overlaps and holes according to the path’s fill rule. The
   [region operations](../src/engine/src/geometry/region.rs) return oriented
   contours so an interior hole subtracts from coverage.
4. Group the transformed edges into horizontal bands of eight pixel rows.
   Each band has ranges for fill and stroke. Horizontal edges contribute
   no signed area and need no storage.
5. Restrict the draw to the intersection of the path bounds and target.
   The [paint shader](../src/engine/src/gpu/paint.glsl) applies colors,
   gradient stops, opacity and eligible clips in the draw.

## Coverage and limits

For a pixel intersected by an edge, integrate the horizontal extent on
one side of that edge over the pixel’s height. The contribution changes
sign when the edge reverses. Summing the contributions before taking the
absolute value cancels a retraced edge. A narrow diagonal can therefore
cover a fraction of a pixel even if it misses the pixel center.

The [coverage builder](../src/engine/src/geometry/coverage.rs) and GPU
shader use this calculation independently. A storage buffer holds the
band range, per-band offsets and four numbers per edge reference. The
renderer bounds preparation work and memory use. It considers authored
paths of up to 2,048 elements for this pass, checks the generated contours
against an 8,192-element limit and allows up to 262,144 band references.
The GPU brush handles up to 16 stops per gradient. Longer gradients and
paths outside these bounds can still be rasterized into a texture. The
renderer chooses its resolution from the transformed size. If the texture
would exceed 8,192 pixels on either axis or 16 megapixels overall, the
renderer paints only the visible viewport.
Simple rectangles and ellipses also have analytic draws that skip the
edge table.

## Checking a change

Use `--profile` to inspect `gpuVectorDraws`. To compare a particular
layer, render a fixed frame again with `LAYERCAKE_DISABLE_GPU_DIRECT_PATH=1`.
Keep the dimensions, preview scale and composition time identical.
Look for gaps at closed seams, accidental joins across pen lifts, filled
holes and lost thin edges. Edge antialiasing can differ between rasterizers.

The [device tests](../tests/engine/gpu.rs) compare pixels for transformed
paths, clipped shapes, open strokes and partial coverage. Enable them with
`-DLAYERCAKE_ENABLE_GPU_TESTS=ON` in the [native build](../README.md#build-and-test).
