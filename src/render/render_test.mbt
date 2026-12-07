// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "nice_ticks produces human-readable bounds" {
  let ticks = @spec.nice_ticks(2.0, 97.0, count=5)
  assert_true(ticks.length() >= 4)
  assert_true(ticks[0] <= 2.0)
  assert_true(ticks[ticks.length() - 1] >= 97.0)
}

///|
test "render_frame produces SVG, TTY, and moonsurf DrawCmds" {
  let xs = [0.0, 1.0, 2.0, 3.0]
  let ys = [1.0, 4.0, 2.5, 6.0]
  let plot = @spec.PlotSpec::{
    title: "Loss",
    subtitle: "epoch",
    x_label: "step",
    y_label: "loss",
    x_scale: @spec.Scale::Linear,
    y_scale: @spec.Scale::Linear,
    theme: @spec.PlotTheme::dark(),
    series: [
      {
        name: "train",
        kind: @spec.GeomKind::Line,
        xs,
        ys,
        labels: [],
        color: None,
        stroke_width: 2.0,
        point_radius: 0.0,
      },
    ],
  }
  let frame = @render.render_frame(plot)
  assert_true(frame.draw.length() > 4)
  let svg = @render.to_svg(plot)
  assert_true(svg.contains("<svg"))
  assert_true(svg.contains("Loss"))
  let ansi = @render.to_tty(plot, cols=60, rows=16)
  assert_true(ansi.length() > 0)
}
