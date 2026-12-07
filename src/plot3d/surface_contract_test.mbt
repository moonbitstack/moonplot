// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "a flat grid still emits one quad per cell" {
  let heights = Array::make(9, 2.0)
  let frame = @plot3d.Surface3D::new(3, 3, heights, title="").to_frame(
    width=400.0,
    height=240.0,
  )
  assert_eq(frame.draw.length(), 4)
  assert_eq(frame.passes_3d.length(), 1)
}

///|
test "a single row emits no quads but keeps the pass" {
  let frame = @plot3d.Surface3D::new(1, 4, [1.0, 2.0, 3.0, 4.0], title="").to_frame()
  assert_eq(frame.draw.length(), 0)
  assert_eq(frame.passes_3d.length(), 1)
}

///|
test "a four by four grid emits nine quads" {
  let heights = Array::make(16, 1.0)
  let frame = @plot3d.Surface3D::new(4, 4, heights, title="").to_frame()
  assert_eq(frame.draw.length(), 9)
}
