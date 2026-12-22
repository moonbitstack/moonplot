// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "screen_to_data inverts data_to_screen across linear and symlog scales" {
  let spec : @spec.PlotSpec = {
    title: "Interactive",
    subtitle: "",
    x_label: "x",
    y_label: "y",
    x_scale: @spec.Scale::Linear,
    y_scale: @spec.Scale::Symlog(0.5),
    theme: @spec.PlotTheme::dark(),
    series: [
      {
        name: "pts",
        kind: @spec.GeomKind::Scatter,
        xs: [0.0, 2.0, 4.0, 6.0],
        ys: [-10.0, 0.0, 5.0, 20.0],
        labels: ["a", "b", "c", "d"],
        color: None,
        stroke_width: 1.0,
        point_radius: 4.0,
      },
    ],
  }
  let layout = @interact.layout_of(spec, width=640.0, height=400.0)
  for i in 0..<4 {
    let x = spec.series[0].xs[i]
    let y = spec.series[0].ys[i]
    let (px, py) = @interact.data_to_screen(layout, x, y)
    let (bx, by) = @interact.screen_to_data(layout, px, py)
    assert_true((bx - x).abs() < 1.0e-11)
    assert_true((by - y).abs() < 1.0e-11)
    let hit = @interact.hit_test(spec, px, py, width=640.0, height=400.0).unwrap()
    assert_eq(hit.series_idx, 0)
    assert_eq(hit.point_idx, i)
  }
  let (p0x, p0y) = @interact.data_to_screen(layout, 1.5, -1.0)
  let (p1x, p1y) = @interact.data_to_screen(layout, 4.5, 6.0)
  let brush = @interact.brush_select(
    spec,
    p0x,
    p0y,
    p1x,
    p1y,
    width=640.0,
    height=400.0,
  )
  assert_eq(brush.indices, [(0, 1), (0, 2)])
  let anchor_px = layout.pad_l + layout.plot_w * 0.4
  let anchor_py = layout.pad_t + layout.plot_h * 0.3
  let (ax_before, ay_before) = @interact.screen_to_data(
    layout, anchor_px, anchor_py,
  )
  let zoomed = @interact.zoom_pan(
    layout,
    zoom_factor=2.0,
    anchor_px~,
    anchor_py~,
  )
  let z_layout : @interact.ViewportLayout = {
    ..layout,
    x0: zoomed.x0,
    x1: zoomed.x1,
    y0: zoomed.y0,
    y1: zoomed.y1,
  }
  let (ax_after, ay_after) = @interact.screen_to_data(
    z_layout, anchor_px, anchor_py,
  )
  assert_true((ax_after - ax_before).abs() < 1.0e-10)
  assert_true((ay_after - ay_before).abs() < 1.0e-10)
}

///|
test "hit_test matches every bar rectangle center" {
  let spec : @spec.PlotSpec = {
    title: "Bars",
    subtitle: "",
    x_label: "",
    y_label: "",
    x_scale: @spec.Scale::Linear,
    y_scale: @spec.Scale::Linear,
    theme: @spec.PlotTheme::light(),
    series: [
      {
        name: "sales",
        kind: @spec.GeomKind::Bar,
        xs: [0.0, 1.0, 2.0],
        ys: [10.0, 25.0, 15.0],
        labels: ["Q1", "Q2", "Q3"],
        color: None,
        stroke_width: 1.0,
        point_radius: 0.0,
      },
    ],
  }
  let layout = @interact.layout_of(spec, width=640.0, height=400.0)
  for i in 0..<3 {
    let (px, py_top) = @interact.data_to_screen(
      layout,
      spec.series[0].xs[i],
      spec.series[0].ys[i],
    )
    let (_, py_base) = @interact.data_to_screen(
      layout,
      spec.series[0].xs[i],
      0.0,
    )
    let hit = @interact.hit_test(
      spec,
      px,
      (py_top + py_base) * 0.5,
      width=640.0,
      height=400.0,
    ).unwrap()
    assert_eq(hit.point_idx, i)
    assert_eq(hit.label, spec.series[0].labels[i])
  }
}
