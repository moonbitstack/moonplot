// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "Surface3D emits Pass3D and isometric fallback DrawCmds" {
  let surf = @plot3d.Surface3D::new(3, 3, [
    0.0, 0.5, 1.0, 0.4, 0.9, 0.6, 0.1, 0.3, 0.2,
  ])
  let frame = surf.to_frame()
  assert_eq(frame.passes_3d.length(), 1)
  assert_eq(frame.draw.length(), 3)
}
