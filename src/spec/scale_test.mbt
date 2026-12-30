// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "scale invert round-trip error below 1e-11" {
  let cases : Array[(@spec.Scale, Double, Double, Array[Double])] = [
    (@spec.Scale::Linear, -50.0, 120.0, [-50.0, -1.5, 0.0, 33.7, 120.0]),
    (@spec.Scale::Log10, 1.0e-3, 1.0e5, [1.0e-3, 0.1, 1.0, 42.5, 1.0e5]),
    (
      @spec.Scale::Symlog(0.5),
      -1000.0,
      1000.0,
      [-1000.0, -2.5, 0.0, 0.25, 1000.0],
    ),
    (@spec.Scale::Sqrt, 0.0, 256.0, [0.0, 1.0, 9.0, 81.0, 256.0]),
    (
      @spec.Scale::Time,
      1700000000.0,
      1700864000.0,
      [1700000000.0, 1700432000.0, 1700864000.0],
    ),
  ]
  for item in cases {
    let (sc, lo, hi, vals) = item
    for v in vals {
      let px = sc.map(v, lo, hi, 56.0, 618.0)
      let back = sc.invert(px, lo, hi, 56.0, 618.0)
      let tol = 1.0e-11 * (1.0 + v.abs())
      assert_true((back - v).abs() < tol)
    }
  }
}

///|
test "scale ticks and format_tick cover symlog, log10, band, and time" {
  let log_ticks = @spec.Scale::Log10.ticks(1.0, 10000.0, count=5)
  assert_true(log_ticks.length() >= 4)
  assert_true(log_ticks[0] <= 1.0)
  assert_true(log_ticks[log_ticks.length() - 1] >= 10000.0)
  let sym_ticks = @spec.Scale::Symlog(1.0).ticks(-100.0, 100.0, count=5)
  assert_true(sym_ticks.contains(0.0))
  let band = @spec.Scale::Band(["alpha", "beta", "gamma"])
  assert_eq(band.format_tick(1.0), "beta")
  assert_eq(@spec.Scale::Time.format_tick(0.0), "00:00:00")
  assert_eq(@spec.Scale::Time.format_tick(1704067200.0), "2024-01-01")
}

///|
test "oklab palettes exhibit monotonic lightness and valid colorbar stops" {
  for
    pal in [
      @spec.ColorPalette::Viridis,
      @spec.ColorPalette::Magma,
      @spec.ColorPalette::Inferno,
      @spec.ColorPalette::Cividis,
    ] {
    let cs = pal.colors(8)
    assert_eq(cs.length(), 8)
    for i in 1..<cs.length() {
      let l_prev = cs[i - 1].to_oklab().x
      let l_cur = cs[i].to_oklab().x
      assert_true(l_cur >= l_prev - 0.02)
    }
  }
  let cb = @spec.Colorbar::new(
    0.0,
    10.0,
    title="Loss",
    palette=@spec.ColorPalette::Viridis,
    steps=5,
  )
  let stops = cb.stops()
  assert_eq(stops.length(), 5)
  assert_eq(stops[0].0, 0.0)
  assert_eq(stops[4].0, 10.0)
}

///|
test "PlotSpec JSON round-trip preserves exact fields and minimal Vega-Lite decodes" {
  let spec : @spec.PlotSpec = {
    title: "Loss",
    subtitle: "epoch",
    x_label: "step",
    y_label: "loss",
    x_scale: @spec.Scale::Linear,
    y_scale: @spec.Scale::Symlog(0.25),
    theme: @spec.PlotTheme::light(),
    series: [
      {
        name: "train",
        kind: @spec.GeomKind::Line,
        xs: [0.0, 1.0, 2.0],
        ys: [1.5, 0.8, 0.3],
        labels: ["a", "b", "c"],
        color: Some(@moonrgba.Color::rgb(37, 99, 235)),
        stroke_width: 2.5,
        point_radius: 4.0,
      },
    ],
  }
  let json_text = spec.to_json_string()
  assert_true(json_text.contains("vega-lite/v5.json"))
  let back = @spec.PlotSpec::from_json_string(json_text)
  assert_eq(back.title, spec.title)
  assert_eq(back.y_scale, @spec.Scale::Symlog(0.25))
  assert_eq(back.series.length(), 1)
  assert_eq(back.series[0].xs, spec.series[0].xs)
  assert_eq(back.series[0].ys, spec.series[0].ys)
  let vl =
    #|{"mark":"point","data":{"values":[{"x":1,"y":2},{"x":2,"y":5}]},"encoding":{"x":{"field":"x"},"y":{"field":"y"}}}
  let parsed = @spec.PlotSpec::from_json_string(vl)
  assert_eq(parsed.series[0].kind, @spec.GeomKind::Scatter)
  assert_eq(parsed.series[0].xs, [1.0, 2.0])
  assert_eq(parsed.series[0].ys, [2.0, 5.0])
}

///|
test "encode_hconcat/vconcat and from_concat_json roundtrip cleanly" {
  let p1 : @spec.PlotSpec = {
    title: "Left",
    subtitle: "",
    x_label: "x",
    y_label: "y",
    x_scale: @spec.Scale::Linear,
    y_scale: @spec.Scale::Linear,
    theme: @spec.PlotTheme::dark(),
    series: [
      {
        name: "a",
        kind: @spec.GeomKind::Line,
        xs: [0.0, 1.0],
        ys: [1.0, 2.0],
        labels: [],
        color: None,
        stroke_width: 2.0,
        point_radius: 4.0,
      },
    ],
  }
  let p2 : @spec.PlotSpec = { ..p1, title: "Right", }
  let hj = @spec.encode_hconcat([p1, p2], title="Pair")
  let decoded_h = @spec.PlotSpec::from_concat_json(hj)
  assert_eq(decoded_h.length(), 2)
  assert_eq(decoded_h[0].title, "Left")
  assert_eq(decoded_h[1].title, "Right")

  let vj = @spec.encode_vconcat([p1, p2], title="Stack")
  let decoded_v = @spec.PlotSpec::from_concat_json(vj)
  assert_eq(decoded_v.length(), 2)
}
