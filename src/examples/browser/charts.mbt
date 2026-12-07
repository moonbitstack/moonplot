// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Chart palette for the plate. The values mirror the `--s1`..`--s4` series
/// tokens of `docs/styles/plate.css`, so a mark drawn here and a mark drawn over
/// it in the page share one colour.
priv struct Palette {
  paper : @moonrgba.Color
  panel : @moonrgba.Color
  grid : @moonrgba.Color
  axis : @moonrgba.Color
  ink : @moonrgba.Color
  s1 : @moonrgba.Color
  s2 : @moonrgba.Color
  s3 : @moonrgba.Color
  s4 : @moonrgba.Color
}

///|
fn palette(dark : Bool) -> Palette {
  if dark {
    {
      paper: @moonrgba.Color::rgb(6, 10, 15),
      panel: @moonrgba.Color::rgb(6, 10, 15),
      grid: @moonrgba.Color::rgb(30, 42, 55),
      axis: @moonrgba.Color::rgb(132, 152, 166),
      ink: @moonrgba.Color::rgb(230, 238, 243),
      s1: @moonrgba.Color::rgb(86, 150, 255),
      s2: @moonrgba.Color::rgb(255, 183, 46),
      s3: @moonrgba.Color::rgb(112, 134, 149),
      s4: @moonrgba.Color::rgb(255, 110, 140),
    }
  } else {
    {
      paper: @moonrgba.Color::rgb(239, 241, 240),
      panel: @moonrgba.Color::rgb(239, 241, 240),
      grid: @moonrgba.Color::rgb(201, 211, 215),
      axis: @moonrgba.Color::rgb(104, 120, 130),
      ink: @moonrgba.Color::rgb(11, 18, 24),
      s1: @moonrgba.Color::rgb(28, 74, 208),
      s2: @moonrgba.Color::rgb(178, 112, 8),
      s3: @moonrgba.Color::rgb(88, 105, 117),
      s4: @moonrgba.Color::rgb(190, 48, 84),
    }
  }
}

///|
fn theme_of(p : Palette) -> @spec.PlotTheme {
  {
    background: p.paper,
    panel: p.panel,
    grid: p.grid,
    axis: p.axis,
    text: p.ink,
    palette: [p.s1, p.s2, p.s3, p.s4],
  }
}

///|
fn hex_digit(v : Int32) -> String {
  let digits = "0123456789abcdef"
  digits.exact_view(start=v, end=v + 1).to_owned()
}

///|
fn hex_of(c : @moonrgba.Color) -> String {
  let (r, g, b) = c.rgb8()
  let out = StringBuilder()
  out.write_string("#")
  for v in [r, g, b] {
    let i = v.to_int()
    out.write_string(hex_digit(i / 16 % 16))
    out.write_string(hex_digit(i % 16))
  }
  out.to_string()
}

///|
/// Plot-area geometry of a rendered frame, in SVG user units. `to_svg` writes one
/// unit per pixel, so these numbers are page pixels when the page renders the
/// figure at its natural size.
priv struct Geom {
  l : Double
  t : Double
  w : Double
  h : Double
  x0 : Double
  x1 : Double
  y0 : Double
  y1 : Double
}

///|
/// The padding `@render.render_frame` reserves when a plot carries no title and
/// no subtitle: 56 on the left for the value axis, 22 on the right, 20 on top,
/// 36 at the bottom for category labels. Titles live in the page, not the frame,
/// so every figure here uses exactly these margins.
fn geom_for(
  width : Double,
  height : Double,
  xs : Array[Double],
  ys : Array[Double],
  bars : Bool,
) -> Geom {
  let mut x0 = 0.0
  let mut x1 = 1.0
  let mut y0 = 0.0
  let mut y1 = 1.0
  let mut has_x = false
  let mut has_y = false
  for x in xs {
    if !has_x {
      x0 = x
      x1 = x
      has_x = true
    } else {
      if x < x0 {
        x0 = x
      }
      if x > x1 {
        x1 = x
      }
    }
  }
  for y in ys {
    if !has_y {
      y0 = y
      y1 = y
      has_y = true
    } else {
      if y < y0 {
        y0 = y
      }
      if y > y1 {
        y1 = y
      }
    }
  }
  if bars {
    x0 = x0 - 0.65
    x1 = x1 + 0.65
    if y0 > 0.0 {
      y0 = 0.0
    }
    y1 = if y1 > 0.0 { y1 * 1.1 } else { 1.0 }
  }
  if x1 == x0 {
    x1 = x0 + 1.0
  }
  if y1 == y0 {
    y1 = y0 + 1.0
  }
  let pw = if width - 78.0 > 40.0 { width - 78.0 } else { 40.0 }
  let ph = if height - 56.0 > 40.0 { height - 56.0 } else { 40.0 }
  { l: 56.0, t: 20.0, w: pw, h: ph, x0, x1, y0, y1, }
}

///|
fn jnum(x : Double) -> Json {
  Json::number(x)
}

///|
fn jnums(xs : Array[Double]) -> Json {
  Json::array(xs.map(jnum))
}

///|
fn jstr(s : String) -> Json {
  Json::string(s)
}

///|
fn jframe(g : Geom) -> Json {
  {
    "l": jnum(g.l),
    "t": jnum(g.t),
    "w": jnum(g.w),
    "h": jnum(g.h),
    "x0": jnum(g.x0),
    "x1": jnum(g.x1),
    "y0": jnum(g.y0),
    "y1": jnum(g.y1),
  }
}

///|
fn jtexts(xs : Array[String]) -> Json {
  Json::array(xs.map(jstr))
}

///|
fn jseries(name : String, color : @moonrgba.Color, ys : Array[Double]) -> Json {
  { "name": jstr(name), "hex": jstr(hex_of(color)), "ys": jnums(ys) }
}

///|
fn ticks_json(lo : Double, hi : Double, count : Int32) -> Json {
  jnums(@spec.nice_ticks(lo, hi, count~))
}

///|
fn index_xs(n : Int32) -> Array[Double] {
  let out : Array[Double] = []
  for i in 0..<n {
    out.push(i.to_double())
  }
  out
}

///|
fn slice(xs : Array[Double], grain : String) -> Array[Double] {
  rollup(xs, grain_group(grain))
}

///|
/// Least-squares quadratic through a point cloud. Three normal equations, solved
/// by Cramer's rule; the residual spread becomes the envelope in the page.
fn fit_quadratic(
  xs : Array[Double],
  ys : Array[Double],
) -> (Double, Double, Double) {
  let s0 = xs.length().to_double()
  let mut s1 = 0.0
  let mut s2 = 0.0
  let mut s3 = 0.0
  let mut s4 = 0.0
  let mut t0 = 0.0
  let mut t1 = 0.0
  let mut t2 = 0.0
  for i in 0..<xs.length() {
    let x = xs[i]
    let y = ys[i]
    let x2 = x * x
    s1 = s1 + x
    s2 = s2 + x2
    s3 = s3 + x2 * x
    s4 = s4 + x2 * x2
    t0 = t0 + y
    t1 = t1 + x * y
    t2 = t2 + x2 * y
  }
  // | s0 s1 s2 | | a |   | t0 |
  // | s1 s2 s3 | | b | = | t1 |
  // | s2 s3 s4 | | c |   | t2 |
  let det = s0 * (s2 * s4 - s3 * s3) -
    s1 * (s1 * s4 - s3 * s2) +
    s2 * (s1 * s3 - s2 * s2)
  if det.abs() < 1.0e-12 {
    return (t0 / s0, 0.0, 0.0)
  }
  let da = t0 * (s2 * s4 - s3 * s3) -
    s1 * (t1 * s4 - s3 * t2) +
    s2 * (t1 * s3 - s2 * t2)
  let db = s0 * (t1 * s4 - s3 * t2) -
    t0 * (s1 * s4 - s3 * s2) +
    s2 * (s1 * t2 - t1 * s2)
  let dc = s0 * (s2 * t2 - s3 * t1) -
    s1 * (s1 * t2 - t1 * s2) +
    t0 * (s1 * s3 - s2 * s2)
  (da / det, db / det, dc / det)
}

///|
fn eval_quad(a : Double, b : Double, c : Double, x : Double) -> Double {
  a + b * x + c * x * x
}

///|
fn fit_samples(
  xs : Array[Double],
  ys : Array[Double],
  steps : Int32,
) -> (Array[Double], Array[Double], Array[Double], Array[Double]) {
  let (a, b, c) = fit_quadratic(xs, ys)
  let mut lo = xs[0]
  let mut hi = xs[0]
  for x in xs {
    if x < lo {
      lo = x
    }
    if x > hi {
      hi = x
    }
  }
  let span = if hi > lo { hi - lo } else { 1.0 }
  let fx : Array[Double] = []
  let fy : Array[Double] = []
  let up : Array[Double] = []
  let dn : Array[Double] = []
  let n = xs.length().to_double()
  let mut ss = 0.0
  for i in 0..<xs.length() {
    let e = ys[i] - eval_quad(a, b, c, xs[i])
    ss = ss + e * e
  }
  let sigma = (ss / n).sqrt()
  for i in 0..<steps {
    let t = i.to_double() / (steps - 1).to_double()
    let x = lo + span * t
    let y = eval_quad(a, b, c, x)
    fx.push(x)
    fy.push(y)
    up.push(y + sigma * 1.35)
    dn.push(y - sigma * 1.35)
  }
  (fx, fy, up, dn)
}

///|
fn svg_of(plot : @grammar.Plot, width : Double, height : Double) -> String {
  @moonplot.svg(plot, width~, height~)
}

///|
fn fmt_auto(v : Double) -> String {
  if v.abs() >= 100.0 {
    fmt_int(v)
  } else if v.abs() >= 10.0 {
    fmt_one(v)
  } else {
    fmt_two(v)
  }
}

///|
fn hero_view(
  d : Deck,
  th : @spec.PlotTheme,
  p : Palette,
  grain : String,
  layers : String,
  width : Double,
  height : Double,
) -> Json {
  let group = grain_group(grain)
  let count = d.actual.length() / group
  let xs = index_xs(count)
  let actual = slice(d.actual, grain)
  let target = slice(d.target, grain)
  let prior = slice(d.prior, grain)
  let labels = grain_labels(grain)
  let mut plot = @moonplot.plot(theme=th)
  if layers.contains("area") {
    plot = plot.geom_area(xs, actual, name="Current", color=Some(p.s1))
  }
  if layers.contains("target") {
    plot = plot.geom_line(xs, target, name="Plan", color=Some(p.s2), width=1.15)
  }
  if layers.contains("prior") {
    plot = plot.geom_line(xs, prior, name="Prior", color=Some(p.s3), width=1.15)
  }
  if !layers.contains("area") &&
    !layers.contains("target") &&
    !layers.contains("prior") {
    plot = plot.geom_line(
      xs,
      actual,
      name="Current",
      color=Some(p.s1),
      width=1.4,
    )
  }
  let spec = plot.spec()
  // The engine draws category labels only for series that carry them; a
  // label-only layer turns the value axis into a named one without plotting a
  // mark or touching the data domain.
  spec.series.push(@spec.Series::{
    name: "Axis",
    kind: @spec.GeomKind::Line,
    xs,
    ys: [],
    labels,
    color: None,
    stroke_width: 0.0,
    point_radius: 0.0,
  })
  let svg = @render.to_svg(spec, width~, height~)
  let all_xs : Array[Double] = []
  let all_ys : Array[Double] = []
  for x in xs {
    all_xs.push(x)
  }
  for y in actual {
    all_ys.push(y)
  }
  for y in target {
    all_ys.push(y)
  }
  for y in prior {
    all_ys.push(y)
  }
  let g = geom_for(width, height, all_xs, all_ys, false)
  let series : Array[Json] = []
  if layers.contains("area") {
    series.push(jseries("Current", p.s1, actual))
  }
  if layers.contains("target") {
    series.push(jseries("Plan", p.s2, target))
  }
  if layers.contains("prior") {
    series.push(jseries("Prior", p.s3, prior))
  }
  if series.is_empty() {
    series.push(jseries("Current", p.s1, actual))
  }
  {
    "svg": jstr(svg),
    "frame": jframe(g),
    "xs": jnums(xs),
    "labels": jtexts(labels),
    "series": Json::array(series),
    "yTicks": ticks_json(g.y0, g.y1, 5),
    "unit": jstr(d.unit),
    "name": jstr(d.name),
    "meta": jstr(d.meta),
    "last": jstr(fmt_auto(actual[actual.length() - 1])),
    "plan": jstr(fmt_auto(target[target.length() - 1])),
    "prior": jstr(fmt_auto(prior[prior.length() - 1])),
    "first": jstr(fmt_auto(actual[0])),
  }
}
