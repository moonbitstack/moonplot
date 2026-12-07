// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn panel_delta(
  d : Deck,
  th : @spec.PlotTheme,
  p : Palette,
  width : Double,
  height : Double,
) -> Json {
  let actual = slice(d.actual, "week")
  let xs = index_xs(actual.length() - 1)
  let values : Array[Double] = []
  for i in 1..<actual.length() {
    values.push(actual[i] - actual[i - 1])
  }
  let labels = grain_labels("week")
  let names : Array[String] = []
  for i in 1..<labels.length() {
    names.push(labels[i])
  }
  let axis : Array[String] = []
  for i in 0..<names.length() {
    axis.push(if i % 4 == 0 { names[i] } else { "" })
  }
  let plot = @moonplot.plot(theme=th).geom_bar(
    axis,
    values,
    name="Change",
    color=Some(p.s1),
  )
  let svg = svg_of(plot, width, height)
  let g = geom_for(width, height, xs, values, true)
  {
    "id": jstr("delta"),
    "kind": jstr("bar"),
    "svg": jstr(svg),
    "frame": jframe(g),
    "xs": jnums(xs),
    "labels": jtexts(names),
    "series": Json::array([jseries("Change", p.s1, values)]),
    "values": jnums(values),
    "yTicks": ticks_json(g.y0, g.y1, 5),
    "baseline": jnum(if g.y0 < 0.0 { 0.0 } else { g.y0 }),
  }
}

///|
fn panel_segments(
  d : Deck,
  th : @spec.PlotTheme,
  p : Palette,
  width : Double,
  height : Double,
) -> Json {
  let values = d.segment_values
  let xs = index_xs(values.length())
  let plot = @moonplot.plot(theme=th).geom_bar(
    d.segments,
    values,
    name="Segment",
  )
  let svg = svg_of(plot, width, height)
  let g = geom_for(width, height, xs, values, true)
  {
    "id": jstr("segments"),
    "kind": jstr("bar"),
    "svg": jstr(svg),
    "frame": jframe(g),
    "xs": jnums(xs),
    "labels": jtexts(d.segments),
    "series": Json::array([jseries("Segment", p.s1, values)]),
    "values": jnums(values),
    "yTicks": ticks_json(g.y0, g.y1, 5),
    "baseline": jnum(if g.y0 < 0.0 { 0.0 } else { g.y0 }),
  }
}

///|
fn panel_scatter(
  d : Deck,
  th : @spec.PlotTheme,
  p : Palette,
  width : Double,
  height : Double,
) -> Json {
  let (fx, fy, up, dn) = fit_samples(d.load, d.response, 40)
  let plot = @moonplot.plot(theme=th)
    .geom_line(fx, up, name="Envelope upper", color=Some(p.s3), width=0.9)
    .geom_line(fx, dn, name="Envelope lower", color=Some(p.s3), width=0.9)
    .geom_line(fx, fy, name="Fit", color=Some(p.s2), width=1.25)
    .geom_scatter(
      d.load,
      d.response,
      name="Samples",
      color=Some(p.s1),
      radius=3.8,
    )
  let svg = svg_of(plot, width, height)
  let all_x : Array[Double] = []
  let all_y : Array[Double] = []
  for x in fx {
    all_x.push(x)
  }
  for y in up {
    all_y.push(y)
  }
  for y in dn {
    all_y.push(y)
  }
  for x in d.load {
    all_x.push(x)
  }
  for y in d.response {
    all_y.push(y)
  }
  let g = geom_for(width, height, all_x, all_y, false)
  {
    "id": jstr("scatter"),
    "kind": jstr("scatter"),
    "svg": jstr(svg),
    "frame": jframe(g),
    "xs": jnums(d.load),
    "labels": jtexts([]),
    "series": Json::array([
      jseries("Samples", p.s1, d.response),
      jseries("Fit", p.s2, fy),
    ]),
    "values": jnums(d.response),
    "load": jnums(d.load),
    "fit": jnums(fy),
    "yTicks": ticks_json(g.y0, g.y1, 5),
  }
}

///|
fn panel_surface(
  d : Deck,
  th : @spec.PlotTheme,
  width : Double,
  height : Double,
) -> Json {
  let surf = @plot3d.Surface3D::new(11, 11, d.surface, title="", theme=th)
  let svg = @svg.render(surf.to_frame(width~, height~))
  { "id": jstr("surface"), "kind": jstr("surface"), "svg": jstr(svg) }
}

///|
/// A measure trace: the same library on a quieter theme, so the brick carries a
/// real plot rather than a decorative squiggle.
fn spark(
  values : Array[Double],
  color : @moonrgba.Color,
  width : Double,
  height : Double,
  dark : Bool,
) -> String {
  let p = palette(dark)
  let th : @spec.PlotTheme = {
    background: @moonrgba.Color::rgb(0, 0, 0, alpha=0.0),
    panel: @moonrgba.Color::rgb(0, 0, 0, alpha=0.0),
    grid: p.grid.with_alpha(0.55),
    axis: p.axis.with_alpha(0.9),
    text: p.axis.with_alpha(0.85),
    palette: [color],
  }
  let xs = index_xs(values.length())
  let plot = @moonplot.plot(theme=th).geom_line(
    xs,
    values,
    name="Trace",
    color=Some(color),
    width=1.5,
  )
  // A trace carries its own scale; a named x axis would only crowd the brick.
  let spec = plot.spec()
  let blank : Array[String] = []
  for _ in 0..<values.length() {
    blank.push("")
  }
  spec.series.push(@spec.Series::{
    name: "Axis",
    kind: @spec.GeomKind::Line,
    xs,
    ys: [],
    labels: blank,
    color: None,
    stroke_width: 0.0,
    point_radius: 0.0,
  })
  @render.to_svg(spec, width~, height~)
}

///|
fn drill_view(
  d : Deck,
  index : Int32,
  dark : Bool,
  width : Double,
  height : Double,
) -> Json {
  let p = palette(dark)
  let th = theme_of(p)
  let n = d.segment_values.length()
  let i = if index < 0 { 0 } else if index >= n { n - 1 } else { index }
  let mut total = 0.0
  for v in d.segment_values {
    total = total + v
  }
  let value = d.segment_values[i]
  let share = if total > 0.0 { value / total } else { 0.0 }
  let weekly : Array[Double] = []
  for v in d.actual {
    weekly.push(v * share)
  }
  let xs = index_xs(weekly.length())
  let labels = grain_labels("week")
  let plot = @moonplot.plot(theme=th)
    .geom_area(xs, weekly, name=d.segments[i], color=Some(p.s1))
    .geom_line(xs, weekly, name="Trace", color=Some(p.s1), width=1.2)
  let svg = svg_of(plot, width, height)
  let g = geom_for(width, height, xs, weekly, false)
  let mut peak = weekly[0]
  let mut sum = 0.0
  for v in weekly {
    if v > peak {
      peak = v
    }
    sum = sum + v
  }
  let mean = sum / weekly.length().to_double()
  let last = weekly[weekly.length() - 1]
  let first = weekly[0]
  let drift = if first > 0.0 { (last - first) / first * 100.0 } else { 0.0 }
  {
    "svg": jstr(svg),
    "frame": jframe(g),
    "xs": jnums(xs),
    "labels": jtexts(labels),
    "series": Json::array([jseries(d.segments[i], p.s1, weekly)]),
    "segment": jstr(d.segments[i]),
    "unit": jstr(d.unit),
    "share": jstr(fmt_one(share * 100.0)),
    "total": jstr(fmt_auto(value)),
    "peak": jstr(fmt_auto(peak)),
    "mean": jstr(fmt_auto(mean)),
    "latest": jstr(fmt_auto(last)),
    "drift": jstr(fmt_one(drift)),
    "rank": jstr("\{i + 1} of \{n}"),
  }
}

///|
fn recipe_view(
  name : String,
  dark : Bool,
  width : Double,
  height : Double,
) -> Json {
  let p = palette(dark)
  let th = theme_of(p)
  if name == "frame" {
    let plot = @moonplot.plot(theme=th).geom_bar(
      ["N3E", "N3P", "N5", "CoWoS", "EUV"],
      [97.9, 95.4, 99.1, 93.8, 96.2],
      name="Yield",
    )
    return { "svg": jstr(svg_of(plot, width, height)), "tty": jstr("") }
  }
  if name == "tty" {
    let xs = [0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0]
    let plot = @moonplot.plot(theme=th).geom_scatter(
      xs,
      [18.0, 24.0, 31.0, 29.0, 38.0, 46.0, 52.0, 61.0],
      name="Load",
      color=Some(p.s1),
      radius=3.0,
    )
    let cells = @moonplot.tty(plot, cols=48, rows=12)
    return { "svg": jstr(svg_of(plot, width, height)), "tty": jstr(cells) }
  }
  if name == "surface" {
    let surf = @plot3d.Surface3D::new(
      11,
      11,
      surface_of("edge"),
      title="",
      theme=th,
    )
    return {
      "svg": jstr(@svg.render(surf.to_frame(width~, height~))),
      "tty": jstr(""),
    }
  }
  if name == "scatter" {
    let load = [12.0, 19.0, 27.0, 34.0, 41.0, 48.0, 56.0, 63.0, 71.0, 79.0]
    let resp = [4.2, 4.9, 5.4, 6.1, 7.0, 8.1, 9.6, 11.4, 13.9, 17.2]
    let plot = @moonplot.plot(theme=th)
      .geom_scatter(load, resp, name="Samples", color=Some(p.s1), radius=3.6)
      .geom_line(load, resp, name="Trend", color=Some(p.s2), width=1.2)
    return { "svg": jstr(svg_of(plot, width, height)), "tty": jstr("") }
  }
  if name == "df" {
    let plot = @moonplot.plot(theme=th)
      .geom_line(
        [1.0, 2.0, 3.0],
        [42.5, 51.0, 64.8],
        name="ARR",
        color=Some(p.s1),
        width=2.0,
      )
      .geom_scatter(
        [1.0, 2.0, 3.0],
        [42.5, 51.0, 64.8],
        name="Quarters",
        color=Some(p.s1),
        radius=3.6,
      )
    return { "svg": jstr(svg_of(plot, width, height)), "tty": jstr("") }
  }
  let xs = [0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0]
  let plot = @moonplot.plot(theme=th)
    .geom_area(
      xs,
      [118.0, 143.0, 161.0, 150.0, 188.0, 214.0, 236.0, 268.0],
      name="Current",
    )
    .geom_line(
      xs,
      [104.0, 122.0, 138.0, 152.0, 168.0, 186.0, 204.0, 222.0],
      name="Plan",
      color=Some(p.s2),
      width=1.1,
    )
  { "svg": jstr(svg_of(plot, width, height)), "tty": jstr("") }
}

///|
#export_name("render_deck")
pub fn render_deck(
  key : String,
  dark : Bool,
  grain : String,
  layers : String,
  width : Double,
  height : Double,
  panel_width : Double,
  panel_height : Double,
) -> String {
  let d = deck_of(key)
  let p = palette(dark)
  let th = theme_of(p)
  let hero = hero_view(d, th, p, grain, layers, width, height)
  let panels : Array[Json] = [
    panel_delta(d, th, p, panel_width, panel_height),
    panel_segments(d, th, p, panel_width, panel_height),
    panel_scatter(d, th, p, panel_width, panel_height),
    panel_surface(d, th, panel_width, panel_height),
  ]
  let sparks : Array[Json] = [
    jstr(spark(d.actual, p.s1, 300.0, 128.0, dark)),
    jstr(spark(d.segment_values, p.s2, 300.0, 128.0, dark)),
    jstr(spark(d.response, p.s4, 300.0, 128.0, dark)),
    jstr(spark(d.load, p.s3, 300.0, 128.0, dark)),
  ]
  let measures : Array[Json] = d.measures.map(fn(m) {
    {
      "id": jstr(m.id),
      "label": jstr(m.label),
      "value": jstr(m.value),
      "unit": jstr(m.unit),
      "delta": jstr(m.delta),
      "tone": jstr(m.tone),
      "note": jstr(m.note),
    }
  })
  let segments : Array[Json] = []
  let mut total = 0.0
  for v in d.segment_values {
    total = total + v
  }
  for i in 0..<d.segments.length() {
    segments.push({
      "label": jstr(d.segments[i]),
      "value": jstr(fmt_auto(d.segment_values[i])),
      "share": jstr(fmt_one(d.segment_values[i] / total * 100.0)),
      "index": jnum(i.to_double()),
    })
  }
  let weekly = slice(d.actual, "week")
  let tty_plot = @moonplot.plot(theme=th).geom_scatter(
    index_xs(weekly.length()),
    weekly,
    name="Current",
    color=Some(p.s1),
    radius=3.0,
  )
  let j : Json = {
    "key": jstr(d.key),
    "name": jstr(d.name),
    "meta": jstr(d.meta),
    "unit": jstr(d.unit),
    "hero": hero,
    "panels": Json::array(panels),
    "sparks": Json::array(sparks),
    "measures": Json::array(measures),
    "segments": Json::array(segments),
    "tty": jstr(@moonplot.tty(tty_plot, cols=64, rows=18)),
  }
  j.stringify()
}

///|
/// The frozen spec behind the hero, for the page's inspector: what the grammar
/// built, in the order the renderer walks it.
#export_name("render_spec")
pub fn render_spec(key : String, grain : String, layers : String) -> String {
  let d = deck_of(key)
  let group = grain_group(grain)
  let count = d.actual.length() / group
  let xs = index_xs(count)
  let actual = slice(d.actual, grain)
  let target = slice(d.target, grain)
  let prior = slice(d.prior, grain)
  let labels = grain_labels(grain)
  let series : Array[Json] = []
  if layers.contains("area") {
    series.push({
      "name": jstr("Current"),
      "kind": jstr("Area"),
      "stroke": jnum(2.0),
      "xs": jnums(xs),
      "ys": jnums(actual),
    })
  }
  if layers.contains("target") {
    series.push({
      "name": jstr("Plan"),
      "kind": jstr("Line"),
      "stroke": jnum(1.15),
      "xs": jnums(xs),
      "ys": jnums(target),
    })
  }
  if layers.contains("prior") {
    series.push({
      "name": jstr("Prior"),
      "kind": jstr("Line"),
      "stroke": jnum(1.15),
      "xs": jnums(xs),
      "ys": jnums(prior),
    })
  }
  let g = geom_for(100.0, 100.0, xs, actual, false)
  let j : Json = {
    "title": jstr(""),
    "subtitle": jstr(""),
    "xScale": jstr("Linear"),
    "yScale": jstr("Linear"),
    "xLabel": jstr(""),
    "yLabel": jstr(d.unit),
    "labels": jtexts(labels),
    "series": Json::array(series),
    "domain": {
      "x0": jnum(g.x0),
      "x1": jnum(g.x1),
      "y0": jnum(g.y0),
      "y1": jnum(g.y1),
    },
    "data": jstr(d.name),
  }
  j.stringify()
}

///|
#export_name("render_drill")
pub fn render_drill(
  key : String,
  index : Int32,
  dark : Bool,
  width : Double,
  height : Double,
) -> String {
  drill_view(deck_of(key), index, dark, width, height).stringify()
}

///|
#export_name("render_recipe")
pub fn render_recipe(
  name : String,
  dark : Bool,
  width : Double,
  height : Double,
) -> String {
  recipe_view(name, dark, width, height).stringify()
}
