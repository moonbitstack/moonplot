// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn j_num(v : Double) -> Json {
  Json::number(v)
}

///|
fn j_str(s : String) -> Json {
  Json::string(s)
}

///|
fn j_arr(xs : Array[Json]) -> Json {
  Json::array(xs)
}

///|
fn j_nums(xs : Array[Double]) -> Json {
  let out : Array[Json] = Array(capacity=xs.length())
  for x in xs {
    out.push(j_num(x))
  }
  j_arr(out)
}

///|
fn j_strs(xs : Array[String]) -> Json {
  let out : Array[Json] = Array(capacity=xs.length())
  for s in xs {
    out.push(j_str(s))
  }
  j_arr(out)
}

///|
fn color_to_json(c : @moonrgba.Color) -> Json {
  let (r, g, b) = c.rgb8()
  Json::object({
    "r": j_num(r.to_double()),
    "g": j_num(g.to_double()),
    "b": j_num(b.to_double()),
    "a": j_num(c.alpha),
  })
}

///|
fn scale_to_json(s : Scale) -> Json {
  match s {
    Linear => Json::object({ "type": j_str("linear") })
    Log => Json::object({ "type": j_str("log") })
    Log10 => Json::object({ "type": j_str("log10") })
    Ordinal => Json::object({ "type": j_str("ordinal") })
    Symlog(lt) =>
      Json::object({ "type": j_str("symlog"), "constant": j_num(lt) })
    Sqrt => Json::object({ "type": j_str("sqrt") })
    Time => Json::object({ "type": j_str("time") })
    Band(cats) =>
      Json::object({ "type": j_str("band"), "domain": j_strs(cats) })
    Quantile(bps) =>
      Json::object({ "type": j_str("quantile"), "domain": j_nums(bps) })
    Threshold(bps) =>
      Json::object({ "type": j_str("threshold"), "domain": j_nums(bps) })
    Custom(tr) =>
      Json::object({ "type": j_str("custom"), "id": j_str(tr.scale_id()) })
  }
}

///|
fn geom_to_str(k : GeomKind) -> String {
  match k {
    Custom(_) => "custom"
    _ => k.name()
  }
}

///|
fn theme_to_json(th : PlotTheme) -> Json {
  let pal : Array[Json] = Array(capacity=th.palette.length())
  for c in th.palette {
    pal.push(color_to_json(c))
  }
  Json::object({
    "background": color_to_json(th.background),
    "panel": color_to_json(th.panel),
    "grid": color_to_json(th.grid),
    "axis": color_to_json(th.axis),
    "text": color_to_json(th.text),
    "palette": j_arr(pal),
  })
}

///|
fn series_to_json(s : Series) -> Json {
  let color_j = match s.color {
    Some(c) => color_to_json(c)
    None => Json::null()
  }
  Json::object({
    "name": j_str(s.name),
    "mark": j_str(geom_to_str(s.kind)),
    "xs": j_nums(s.xs),
    "ys": j_nums(s.ys),
    "labels": j_strs(s.labels),
    "color": color_j,
    "stroke_width": j_num(s.stroke_width),
    "point_radius": j_num(s.point_radius),
  })
}

///|
/// Serialise a `PlotSpec` to a lossless Vega-Lite v5 compatible `Json` document.
pub fn PlotSpec::to_json(self : PlotSpec) -> Json {
  let layers : Array[Json] = Array(capacity=self.series.length())
  for s in self.series {
    layers.push(series_to_json(s))
  }
  Json::object({
    "$schema": j_str("https://vega.github.io/schema/vega-lite/v5.json"),
    "title": j_str(self.title),
    "subtitle": j_str(self.subtitle),
    "x_label": j_str(self.x_label),
    "y_label": j_str(self.y_label),
    "x_scale": scale_to_json(self.x_scale),
    "y_scale": scale_to_json(self.y_scale),
    "theme": theme_to_json(self.theme),
    "layer": j_arr(layers),
  })
}

///|
/// Encode multiple `PlotSpec` panels as a Vega-Lite `hconcat` JSON document.
pub fn encode_hconcat(specs : Array[PlotSpec], title~ : String = "") -> Json {
  let items : Array[Json] = Array(capacity=specs.length())
  for s in specs {
    items.push(s.to_json())
  }
  Json::object({
    "$schema": j_str("https://vega.github.io/schema/vega-lite/v5.json"),
    "title": j_str(title),
    "hconcat": j_arr(items),
  })
}

///|
/// Encode multiple `PlotSpec` panels as a Vega-Lite `vconcat` JSON document.
pub fn encode_vconcat(specs : Array[PlotSpec], title~ : String = "") -> Json {
  let items : Array[Json] = Array(capacity=specs.length())
  for s in specs {
    items.push(s.to_json())
  }
  Json::object({
    "$schema": j_str("https://vega.github.io/schema/vega-lite/v5.json"),
    "title": j_str(title),
    "vconcat": j_arr(items),
  })
}

///|
/// Encode a faceted group of `PlotSpec` panels as a Vega-Lite `facet` JSON document.
pub fn encode_facet(
  field : String,
  labels : Array[String],
  specs : Array[PlotSpec],
  title~ : String = "",
  columns~ : Int32 = 2,
) -> Json {
  let panels : Array[Json] = Array(capacity=specs.length())
  for i in 0..<specs.length() {
    let lbl = if i < labels.length() { labels[i] } else { "\{i}" }
    panels.push(
      Json::object({ "label": j_str(lbl), "spec": specs[i].to_json() }),
    )
  }
  Json::object({
    "$schema": j_str("https://vega.github.io/schema/vega-lite/v5.json"),
    "title": j_str(title),
    "facet": Json::object({ "field": j_str(field), "type": j_str("nominal") }),
    "columns": j_num(columns.to_double()),
    "panels": j_arr(panels),
  })
}

///|
/// Serialise a `PlotSpec` to a compact JSON string.
pub fn PlotSpec::to_json_string(self : PlotSpec) -> String {
  @moonjson.dumps(self.to_json())
}

///|
fn opt_str(m : Map[String, Json], key : String, fallback : String) -> String {
  match m.get(key) {
    Some(String(s)) => s
    _ => fallback
  }
}

///|
fn opt_num(m : Map[String, Json], key : String, fallback : Double) -> Double {
  match m.get(key) {
    Some(Number(n, ..)) => n
    _ => fallback
  }
}

///|
fn opt_num_arr(m : Map[String, Json], key : String) -> Array[Double] {
  match m.get(key) {
    Some(Array(items)) => {
      let out : Array[Double] = []
      for item in items {
        match item {
          Number(n, ..) => out.push(n)
          _ => ()
        }
      }
      out
    }
    _ => []
  }
}

///|
fn opt_str_arr(m : Map[String, Json], key : String) -> Array[String] {
  match m.get(key) {
    Some(Array(items)) => {
      let out : Array[String] = []
      for item in items {
        match item {
          String(s) => out.push(s)
          _ => ()
        }
      }
      out
    }
    _ => []
  }
}

///|
fn color_from_json(j : Json) -> @moonrgba.Color raise SpecError {
  match j {
    String(s) =>
      match @moonrgba.Color::decode_opt(s) {
        Some(c) => c
        None => raise SpecError::InvalidValue("invalid color string: \{s}")
      }
    Object(m) =>
      @moonrgba.Color::rgb(
        opt_num(m, "r", 0.0).to_int(),
        opt_num(m, "g", 0.0).to_int(),
        opt_num(m, "b", 0.0).to_int(),
        alpha=opt_num(m, "a", 1.0),
      )
    _ => raise SpecError::InvalidValue("expected color object or string")
  }
}

///|
fn scale_from_name(t : String, m : Map[String, Json]?) -> Scale raise SpecError {
  let num = fn(k, d) {
    match m {
      Some(mm) => opt_num(mm, k, d)
      None => d
    }
  }
  let strs = fn(k) {
    match m {
      Some(mm) => opt_str_arr(mm, k)
      None => []
    }
  }
  let nums = fn(k) {
    match m {
      Some(mm) => opt_num_arr(mm, k)
      None => []
    }
  }
  match t {
    "linear" => Scale::Linear
    "log" => Scale::Log
    "log10" => Scale::Log10
    "ordinal" => Scale::Ordinal
    "symlog" => Scale::Symlog(num("constant", 1.0))
    "sqrt" => Scale::Sqrt
    "time" => Scale::Time
    "band" => Scale::Band(strs("domain"))
    "quantile" => Scale::Quantile(nums("domain"))
    "threshold" => Scale::Threshold(nums("domain"))
    _ => raise SpecError::InvalidValue("unknown scale type: \{t}")
  }
}

///|
fn scale_from_json(j : Json) -> Scale raise SpecError {
  match j {
    String(t) => scale_from_name(t, None)
    Object(m) => scale_from_name(opt_str(m, "type", "linear"), Some(m))
    _ => raise SpecError::InvalidValue("expected scale object or string")
  }
}

///|
fn geom_from_str(s : String) -> GeomKind raise SpecError {
  match s {
    "line" => GeomKind::Line
    "point" | "scatter" => GeomKind::Scatter
    "bar" => GeomKind::Bar
    "area" => GeomKind::Area
    "hist" | "histogram" => GeomKind::Histogram
    "rect" | "heatmap" => GeomKind::Heatmap
    "boxplot" => GeomKind::BoxPlot
    "ribbon" => GeomKind::Ribbon
    "errorbar" => GeomKind::ErrorBar
    "errorband" => GeomKind::ErrorBand
    "violin" => GeomKind::Violin
    "raincloud" => GeomKind::Raincloud
    "contour" => GeomKind::Contour
    "rule" | "segment" => GeomKind::Segment
    "text" => GeomKind::Text
    "candlestick" => GeomKind::Candlestick
    "clustermap" => GeomKind::Clustermap
    "radar" => GeomKind::Radar
    "sankey" => GeomKind::Sankey
    "treemap" => GeomKind::Treemap
    "sunburst" => GeomKind::Sunburst
    _ => raise SpecError::InvalidValue("unknown mark kind: \{s}")
  }
}

///|
fn opt_color(
  m : Map[String, Json],
  key : String,
  fallback : @moonrgba.Color,
) -> @moonrgba.Color raise SpecError {
  match m.get(key) {
    Some(v) => color_from_json(v)
    None => fallback
  }
}
