// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "concave U-shaped polygon lasso selection" {
  // U-shaped polygon in screen space
  let u_poly = [
    (0.0, 0.0),
    (100.0, 0.0),
    (100.0, 100.0),
    (70.0, 100.0),
    (70.0, 40.0),
    (30.0, 40.0),
    (30.0, 100.0),
    (0.0, 100.0),
  ]
  assert_true(@interact.point_in_polygon(15.0, 80.0, u_poly))
  assert_true(@interact.point_in_polygon(85.0, 80.0, u_poly))
  assert_true(@interact.point_in_polygon(50.0, 20.0, u_poly))
  // Concave notch inside the U must be excluded
  assert_true(!@interact.point_in_polygon(50.0, 75.0, u_poly))
  // Outside bbox
  assert_true(!@interact.point_in_polygon(150.0, 50.0, u_poly))
}

///|
test "parcoords_select and SelectionSignal bitmap" {
  let rows = [[0.1, 0.9], [0.5, 0.5], [0.8, 0.2]]
  let matched = @interact.parcoords_select(rows, [(0, 0.4, 0.9), (1, 0.1, 0.6)])
  assert_eq(matched, [1, 2])
  let sig = @interact.SelectionSignal::PolygonLasso(indices=[
    (0, 1),
    (0, 2),
    (1, 1),
  ])
  assert_eq(sig.row_indices(), [1, 2])
  assert_eq(sig.to_bitmap(4), [false, true, true, false])
}
