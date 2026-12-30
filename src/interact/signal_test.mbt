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
  assert_true(sig.to_json().stringify().contains("\"kind\":\"lasso\""))
}

///|
test "lasso_select end-to-end on PlotSpec" {
  let plot : @spec.PlotSpec = {
    title: "Lasso",
    subtitle: "",
    x_label: "x",
    y_label: "y",
    x_scale: @spec.Scale::Linear,
    y_scale: @spec.Scale::Linear,
    theme: @spec.PlotTheme::dark(),
    series: [
      {
        name: "pts",
        kind: @spec.GeomKind::Scatter,
        xs: [0.0, 5.0, 10.0],
        ys: [0.0, 5.0, 10.0],
        labels: [],
        color: None,
        stroke_width: 1.0,
        point_radius: 4.0,
      },
    ],
  }
  let layout = @interact.layout_of(plot, width=400.0, height=300.0)
  let (cx, cy) = @interact.data_to_screen(layout, 5.0, 5.0)
  let box_poly = [
    (cx - 20.0, cy - 20.0),
    (cx + 20.0, cy - 20.0),
    (cx + 20.0, cy + 20.0),
    (cx - 20.0, cy + 20.0),
  ]
  let sel = @interact.lasso_select(plot, box_poly, width=400.0, height=300.0)
  assert_eq(sel.indices, [(0, 1)])
  let sig = @interact.SelectionSignal::PolygonLasso(indices=sel.indices)
  assert_eq(sig.to_bitmap(3), [false, true, false])
}
