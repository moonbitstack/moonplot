// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn contract_spec(series : Array[@spec.Series]) -> @spec.PlotSpec {
  {
    title: "",
    subtitle: "",
    x_label: "",
    y_label: "",
    x_scale: @spec.Scale::Linear,
    y_scale: @spec.Scale::Linear,
    theme: @spec.PlotTheme::light(),
    series,
  }
}

///|
fn contract_series(
  kind : @spec.GeomKind,
  xs : Array[Double],
  ys : Array[Double],
) -> @spec.Series {
  {
    name: "s",
    kind,
    xs,
    ys,
    labels: [],
    color: None,
    stroke_width: 2.0,
    point_radius: 0.0,
  }
}

///|
test "every geom puts marks in the frame" {
  let xs = [0.0, 1.0, 2.0]
  let ys = [4.0, 9.0, 6.0]
  let cases : Array[(@spec.GeomKind, String)] = [
    (@spec.GeomKind::Line, "<path"),
    (@spec.GeomKind::Area, "<path"),
    (@spec.GeomKind::Bar, "<rect"),
    (@spec.GeomKind::Scatter, "<circle"),
  ]
  for pair in cases {
    let (kind, needle) = pair
    let svg = @render.to_svg(contract_spec([contract_series(kind, xs, ys)]))
    assert_true(svg.contains(needle))
  }
}

///|
test "a bar chart keeps zero inside the value axis" {
  let plot = contract_spec([
    contract_series(@spec.GeomKind::Bar, [0.0, 1.0, 2.0], [120.0, 180.0, 90.0]),
  ])
  let svg = @render.to_svg(plot, width=480.0, height=300.0)
  // nice_ticks(0, 198) starts at zero, so the first bar grows from the floor.
  assert_true(svg.contains(">0<"))
  assert_true(svg.contains("<rect"))
}

///|
test "a zero point radius falls back to the default marker size" {
  let plot = contract_spec([
    contract_series(@spec.GeomKind::Scatter, [1.0, 2.0], [3.0, 5.0]),
  ])
  let svg = @render.to_svg(plot)
  assert_true(svg.contains("r=\"4\""))
}

///|
test "the terminal projection keeps the value axis labels" {
  let plot = contract_spec([
    contract_series(@spec.GeomKind::Line, [0.0, 1.0, 2.0], [100.0, 200.0, 150.0]),
  ])
  let ansi = @render.to_tty(plot, cols=48, rows=12)
  assert_true(ansi.contains("100"))
  assert_true(ansi.contains("200"))
}

///|
test "a titled frame renders its title, an untitled one keeps the margin" {
  let xs = [0.0, 1.0]
  let ys = [1.0, 2.0]
  let bare = contract_series(@spec.GeomKind::Line, xs, ys)
  let untitled = contract_spec([bare])
  let plain = @render.to_svg(untitled, width=400.0, height=200.0)
  let badged : @spec.PlotSpec = { ..untitled, title: "Throughput", }
  let titled = @render.to_svg(badged, width=400.0, height=200.0)
  assert_true(titled.contains("Throughput"))
  assert_true(titled.length() > plain.length())
}
