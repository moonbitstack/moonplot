// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
struct SquareScale {
  id : String
}

///|
impl @spec.ScaleTransform for SquareScale with fn scale_id(self) {
  self.id
}

///|
impl @spec.ScaleTransform for SquareScale with fn transform(_self, v) {
  v * v
}

///|
impl @spec.ScaleTransform for SquareScale with fn inverse_transform(_self, t) {
  t.sqrt()
}

///|
test "extended_ticks narrow, zero-crossing, and degenerate" {
  let narrow = @spec.extended_ticks(1.0e-9, 3.7e-9, count=5)
  assert_true(narrow.length() >= 2 && narrow.length() <= 16)
  assert_true(narrow[0] <= 1.0e-9 + 1.0e-12)
  assert_true(narrow[narrow.length() - 1] >= 3.7e-9 - 1.0e-12)

  let cross = @spec.extended_ticks(-12.3, 18.7, count=5)
  assert_true(cross.length() >= 2)
  assert_true(cross[0] <= -12.3)
  assert_true(cross[cross.length() - 1] >= 18.7)

  let flat = @spec.extended_ticks(5.0, 5.0, count=5)
  assert_true(flat.length() >= 2)
}

///|
test "time_ticks and moondate formatting" {
  let ticks = @spec.time_ticks(0.0, 86400.0 * 10.0, count=5)
  assert_true(ticks.length() >= 3)
  let day_lbl = @spec.format_time_tick(86400.0, span_secs=86400.0 * 5.0)
  assert_eq(day_lbl, "1970-01-02")
  let clk_lbl = @spec.format_time_tick(3661.0, span_secs=7200.0)
  assert_eq(clk_lbl, "01:01:01")
}

///|
test "oklch_wheel, turbo, plasma, quantile, threshold, and custom scale" {
  let wheel = @spec.ColorPalette::OklchWheel(6).colors(6)
  assert_eq(wheel.length(), 6)
  assert_true(@spec.ColorPalette::OklchWheel(6).is_cvd_safe())
  assert_true(!@spec.ColorPalette::Turbo.is_cvd_safe())
  let turbo = @spec.ColorPalette::Turbo.colors(5)
  let plasma = @spec.ColorPalette::Plasma.colors(5)
  assert_eq(turbo.length(), 5)
  assert_eq(plasma.length(), 5)

  let q = @spec.Scale::Quantile([0.0, 10.0, 50.0, 100.0])
  let t = q.transform(30.0)
  let back = q.inverse_transform(t)
  assert_true((back - 30.0).abs() < 1.0e-9)

  let custom = @spec.Scale::Custom(SquareScale::{ id: "sq", })
  assert_true(
    (custom.inverse_transform(custom.transform(7.0)) - 7.0).abs() < 1.0e-9,
  )
}

///|
test "knob config resolve and limits guard" {
  let cfg = @spec.PlotThemeConfig::resolve(
    preset=@spec.LayoutPreset::Paper,
    mode=@spec.ThemeMode::Scheduled,
    font_size=12.0,
  )
  assert_eq(cfg.font_size, 12.0)
  let light = cfg.to_theme(hour=12)
  let dark = cfg.to_theme(hour=22)
  assert_true(light.background.rgb8() != dark.background.rgb8())

  let limits = @spec.PlotLimits::strict()
  let huge_xs = Array::make(limits.max_points + 5, 1.0)
  let raw : Json = {
    "title": "too big",
    "layer": [
      {
        "name": "s",
        "mark": "point",
        "xs": huge_xs.map(fn(x) { Json::number(x) }),
        "ys": [],
      },
    ],
  }
  let mut caught = false
  let _ = @spec.PlotSpec::from_json_with_limits(raw, limits) catch {
    e => {
      assert_eq(@spec.SpecError::error_class(e), @moonward.ErrorClass::Exceeded)
      caught = true
      @spec.PlotSpec::{
        title: "",
        subtitle: "",
        x_label: "",
        y_label: "",
        x_scale: @spec.Scale::Linear,
        y_scale: @spec.Scale::Linear,
        theme: @spec.PlotTheme::dark(),
        series: [],
      }
    }
  }
  assert_true(caught)
}

///|
test "facet JSON round-trip and concat decode" {
  let make_spec = fn(t : String, ys : Array[Double]) -> @spec.PlotSpec {
    {
      title: t,
      subtitle: "",
      x_label: "x",
      y_label: "y",
      x_scale: @spec.Scale::Linear,
      y_scale: @spec.Scale::Linear,
      theme: @spec.PlotTheme::dark(),
      series: [
        {
          name: t,
          kind: @spec.GeomKind::Line,
          xs: [0.0, 1.0, 2.0],
          ys,
          labels: [],
          color: None,
          stroke_width: 2.0,
          point_radius: 4.0,
        },
      ],
    }
  }
  let s1 = make_spec("A", [1.0, 2.0, 3.0])
  let s2 = make_spec("B", [3.0, 2.0, 1.0])
  let fj = @spec.encode_facet("grp", ["A", "B"], [s1, s2], title="Facets")
  let (field, labels, panels) = @spec.PlotSpec::from_facet_json(fj)
  assert_eq(field, "grp")
  assert_eq(labels, ["A", "B"])
  assert_eq(panels.length(), 2)
  assert_eq(panels[0].title, "A")
  assert_eq(panels[1].title, "B")
  let hj = @spec.encode_hconcat([s1, s2], title="H")
  assert_eq(@spec.PlotSpec::from_concat_json(hj).length(), 2)
  let vj = @spec.encode_vconcat([s1, s2], title="V")
  assert_eq(@spec.PlotSpec::from_concat_json(vj).length(), 2)
}
