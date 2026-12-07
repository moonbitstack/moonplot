// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn main {
  let df = try! @col.DataFrame::new([
    @col.Series::from_f64("step", [0.0, 1.0, 2.0, 3.0]),
    @col.Series::from_f64("loss", [1.2, 0.8, 0.45, 0.25]),
  ])
  let p = try! @moonplot.plot()
    .title("Training Curve")
    .from_df(df, x="step", y="loss")
    .geom_scatter([0.0, 1.0, 2.0, 3.0], [1.2, 0.8, 0.45, 0.25], name="pts")
  let svg = @moonplot.svg(p)
  let tty = @moonplot.tty(p, cols=60, rows=16)
  let f3d = @moonplot.surface3d(3, 3, [
    0.1, 0.4, 0.9, 0.3, 0.8, 0.5, 0.2, 0.4, 0.3,
  ]).to_frame()
  let rec = @record.snapshot(f3d)
  println("svg=\{svg.length()} tty=\{tty.length()} rec3d=\{rec.length()}")
}
