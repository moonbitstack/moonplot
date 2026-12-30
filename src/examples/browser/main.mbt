// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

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
    color=p.s1,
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
