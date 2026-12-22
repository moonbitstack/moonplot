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

///|
test "PlotSpec JSON round-trip yields byte-identical SVG" {
  let plot = @grammar.Plot::new(theme=@spec.PlotTheme::light())
    .title("RoundTrip")
    .x_label("step")
    .y_label("loss")
    .scales(y=@spec.Scale::Symlog(0.5))
    .geom_line([0.0, 1.0, 2.0, 3.0], [-2.0, 0.0, 1.5, 4.0], name="train")
    .geom_scatter([0.0, 2.0], [-2.0, 1.5], name="ckpt")
    .spec()
  let svg1 = @render.to_svg(plot, width=640.0, height=400.0)
  let roundtrip = @spec.PlotSpec::from_json_string(plot.to_json_string())
  let svg2 = @render.to_svg(roundtrip, width=640.0, height=400.0)
  assert_eq(svg1, svg2)
}

///|
test "grid_to_svg, canvas JSON, PDF 1.4, and PNG exports are valid and non-blank" {
  let p1 = @grammar.Plot::new()
    .title("A")
    .geom_line([0.0, 1.0, 2.0], [1.0, 3.0, 2.0])
    .spec()
  let p2 = @grammar.Plot::new()
    .title("B")
    .geom_bar(["x", "y"], [5.0, 8.0])
    .spec()
  let g = @grammar.ChartGrid::single(p1).beside(@grammar.ChartGrid::single(p2))
  let gsvg = @render.grid_to_svg(g, width=800.0, height=320.0)
  assert_true(gsvg.contains("<svg"))
  assert_true(gsvg.contains(">A<"))
  assert_true(gsvg.contains(">B<"))
  let cjson = @render.to_canvas_commands(p1).stringify()
  assert_true(cjson.contains("\"commands\""))
  let pdf = @render.to_pdf(p1, width=320.0, height=200.0)
  assert_true(pdf.length() > 100)
  assert_eq(pdf[0], b'%')
  assert_eq(pdf[1], b'P')
  assert_eq(pdf[2], b'D')
  assert_eq(pdf[3], b'F')
  let png = @render.to_png(p1, width=120, height=80)
  assert_true(png.length() > 100)
  assert_eq(png[0], b'\x89')
  assert_eq(png[1], b'P')
  assert_eq(png[2], b'N')
  assert_eq(png[3], b'G')
  let rgba = @render.to_rgba(p1, width=120, height=80)
  assert_eq(rgba.length(), 120 * 80 * 4)
  // Verify at least one rendered pixel differs from the background.
  let (br, bg, bb) = p1.theme.background.rgb8()
  let mut diff = 0
  for i in 0..<(120 * 80) {
    let idx = i * 4
    if rgba[idx].to_int() != br ||
      rgba[idx + 1].to_int() != bg ||
      rgba[idx + 2].to_int() != bb {
      diff = diff + 1
    }
  }
  assert_true(diff > 100)
}
