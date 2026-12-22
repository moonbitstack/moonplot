// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "five_number_summary matches exact Type-7 quartiles and outliers" {
  let vals = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 100.0]
  let f = @grammar.five_number_summary(vals)
  assert_true((f.q1 - 3.25).abs() < 1.0e-12)
  assert_true((f.median - 5.5).abs() < 1.0e-12)
  assert_true((f.q3 - 7.75).abs() < 1.0e-12)
  assert_eq(f.outliers.length(), 1)
  assert_eq(f.outliers[0], 100.0)
  assert_eq(f.whisker_lo, 1.0)
  assert_eq(f.whisker_hi, 9.0)
}

///|
test "from_df_aes groups categorical series with matched legend entries" {
  let df = @col.DataFrame::new([
    @col.Series::from_f64("step", [0.0, 1.0, 0.0, 1.0]),
    @col.Series::from_f64("loss", [2.0, 1.0, 2.4, 1.2]),
    @col.Series::from_str("split", ["train", "train", "val", "val"]),
  ])
  let p = @grammar.Plot::new().from_df_aes(
    df,
    @grammar.Aes::new("step", "loss", color="split"),
  )
  let leg = p.legend_entries()
  assert_eq(leg.length(), 2)
  assert_eq(leg[0].label, "train")
  assert_eq(leg[1].label, "val")
  assert_eq(p.spec().series.length(), 2)
  assert_eq(p.spec().series[0].color.unwrap().rgb8(), leg[0].color.rgb8())
  assert_eq(p.spec().series[1].color.unwrap().rgb8(), leg[1].color.rgb8())
}

///|
test "statistical geoms and marching squares circle contour accuracy" {
  let samples = [1.0, 2.0, 2.5, 3.0, 3.5, 4.0, 5.0, 15.0]
  let p = @grammar.Plot::new()
    .geom_boxplot([("g1", samples)])
    .geom_violin([("g1", samples)])
    .geom_density(samples)
    .geom_ecdf(samples)
    .geom_ribbon([0.0, 1.0, 2.0], [0.0, 0.5, 1.0], [1.0, 1.5, 2.0])
    .geom_errorbar([0.0, 1.0], [2.0, 3.0], [0.2, 0.3], [0.4, 0.5])
    .geom_smooth([0.0, 1.0, 2.0, 3.0, 4.0], [1.0, 3.0, 5.0, 7.0, 9.0])
    .geom_smooth(
      [0.0, 1.0, 2.0, 3.0, 4.0],
      [0.0, 1.0, 4.0, 9.0, 16.0],
      mode=@grammar.SmoothMethod::Loess(0.6),
    )
    .geom_heatmap([[1.0, 2.0], [3.0, 4.0]], x_labels=["c0", "c1"], y_labels=[
      "r0", "r1",
    ])
  assert_true(p.spec().series.length() >= 10)
  // Marching squares on x^2 + y^2 grid at level 1.0
  let n = 15
  let coords : Array[Double] = Array::makei(n, fn(i) {
    -1.5 + 3.0 * i.to_double() / (n - 1).to_double()
  })
  let grid : Array[Array[Double]] = Array::makei(n, fn(r) {
    Array::makei(n, fn(c) { coords[c] * coords[c] + coords[r] * coords[r] })
  })
  let segs = @grammar.marching_squares(grid, coords, coords, 1.0)
  assert_true(segs.length() >= 16)
  for s in segs {
    let r0 = (s.0 * s.0 + s.1 * s.1).sqrt()
    let r1 = (s.2 * s.2 + s.3 * s.3).sqrt()
    assert_true((r0 - 1.0).abs() < 0.08)
    assert_true((r1 - 1.0).abs() < 0.08)
  }
}

///|
test "facet_wrap, facet_grid, coord_flip, coord_polar, and ChartGrid composition" {
  let df = @col.DataFrame::new([
    @col.Series::from_str("row", ["A", "A", "B", "B"]),
    @col.Series::from_str("col", ["X", "Y", "X", "Y"]),
    @col.Series::from_f64("x", [0.0, 1.0, 0.0, 1.0]),
    @col.Series::from_f64("y", [1.0, 2.0, 3.0, 4.0]),
  ])
  let wrap = @grammar.facet_wrap(df, col="row", x="x", y="y", ncol=2)
  assert_eq(wrap.rows, 1)
  assert_eq(wrap.cols, 2)
  assert_eq(wrap.panels.length(), 2)
  let fg = @grammar.facet_grid(df, rows="row", cols="col", x="x", y="y")
  assert_eq(fg.rows, 2)
  assert_eq(fg.cols, 2)
  assert_eq(fg.panels.length(), 4)
  assert_true(fg.shared_x && fg.shared_y)
  let s1 = @grammar.Plot::new()
    .title("L")
    .geom_line([0.0, 1.0], [10.0, 20.0])
    .spec()
  let flipped = @grammar.coord_flip(s1)
  assert_eq(flipped.series[0].xs, [10.0, 20.0])
  assert_eq(flipped.series[0].ys, [0.0, 1.0])
  let polar = @grammar.coord_polar(s1)
  assert_eq(polar.series[0].xs.length(), 2)
  let g = @grammar.ChartGrid::single(s1).beside(
    @grammar.ChartGrid::single(flipped),
  )
  assert_eq(g.cols, 2)
  let g2 = g.above(@grammar.ChartGrid::single(polar))
  assert_eq(g2.rows, 2)
  assert_eq(g2.panels.length(), 3)
}
