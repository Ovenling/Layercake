# Noctalia transition attribution

`src/effects/transition.glsl` and `src/engine/src/effects/transition.rs` adapt the
lock screen transition formulas from [Noctalia](https://github.com/noctalia-dev/noctalia),
copyright 2026 noctalia-dev, under the [MIT license](LICENSE).

Source: `src/render/programs/lockscreen_transition_program.cpp`, Git blob
`cd50c10ca92a2e3aea26cfcac1a84a6b43efe4f6` (inspected 2026-10-18).

Layercake changes include the Rust software implementation, complementary
premultiplied-alpha scene blending, Layercake's direction convention, exact
endpoint handling, a radius bound for off-canvas honeycomb centers,
deterministic integer cell noise for CPU/GPU agreement, and explicit
transition parameters.
