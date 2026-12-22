// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Error raised when decoding a Vega-Lite JSON `PlotSpec`.
#derive(Eq, Debug)
pub(all) suberror SpecError {
  InvalidJson(String)
  MissingField(String)
  InvalidValue(String)
}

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
fn color_from_json(j : Json) -> @moonrgba.Color raise SpecError {
  match j {
    String(s) =>
      match @moonrgba.Color::decode_opt(s) {
        Some(c) => c
        None => raise SpecError::InvalidValue("invalid color string: \{s}")
      }
    Object(m) => {
      let r = opt_num(m, "r", 0.0).to_int()
      let g = opt_num(m, "g", 0.0).to_int()
      let b = opt_num(m, "b", 0.0).to_int()
      let a = opt_num(m, "a", 1.0)
      @moonrgba.Color::rgb(r, g, b, alpha=a)
    }
    _ => raise SpecError::InvalidValue("expected color object or string")
  }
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
  }
}

///|
fn scale_from_json(j : Json) -> Scale raise SpecError {
  match j {
    String(t) =>
      match t {
        "linear" => Scale::Linear
        "log" => Scale::Log
        "log10" => Scale::Log10
        "ordinal" => Scale::Ordinal
        "symlog" => Scale::Symlog(1.0)
        "sqrt" => Scale::Sqrt
        "time" => Scale::Time
        "band" => Scale::Band([])
        _ => raise SpecError::InvalidValue("unknown scale type: \{t}")
      }
    Object(m) => {
      let t = opt_str(m, "type", "linear")
      match t {
        "linear" => Scale::Linear
        "log" => Scale::Log
        "log10" => Scale::Log10
        "ordinal" => Scale::Ordinal
        "symlog" => Scale::Symlog(opt_num(m, "constant", 1.0))
        "sqrt" => Scale::Sqrt
        "time" => Scale::Time
        "band" => Scale::Band(opt_str_arr(m, "domain"))
        _ => raise SpecError::InvalidValue("unknown scale type: \{t}")
      }
    }
    _ => raise SpecError::InvalidValue("expected scale object or string")
  }
}

///|
fn geom_to_str(k : GeomKind) -> String {
  match k {
    Line => "line"
    Scatter => "point"
    Bar => "bar"
    Area => "area"
    Histogram => "hist"
    Heatmap => "rect"
    BoxPlot => "boxplot"
    Ribbon => "ribbon"
    ErrorBar => "errorbar"
    Violin => "violin"
    Contour => "contour"
    Segment => "rule"
    Text => "text"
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
    "violin" => GeomKind::Violin
    "contour" => GeomKind::Contour
    "rule" | "segment" => GeomKind::Segment
    "text" => GeomKind::Text
    _ => raise SpecError::InvalidValue("unknown mark kind: \{s}")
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
fn theme_from_json(j : Json) -> PlotTheme raise SpecError {
  match j {
    String("light") => PlotTheme::light()
    String("dark") => PlotTheme::dark()
    Object(m) => {
      let base = PlotTheme::dark()
      let bg = match m.get("background") {
        Some(v) => color_from_json(v)
        None => base.background
      }
      let panel = match m.get("panel") {
        Some(v) => color_from_json(v)
        None => base.panel
      }
      let grid = match m.get("grid") {
        Some(v) => color_from_json(v)
        None => base.grid
      }
      let axis = match m.get("axis") {
        Some(v) => color_from_json(v)
        None => base.axis
      }
      let text = match m.get("text") {
        Some(v) => color_from_json(v)
        None => base.text
      }
      let palette : Array[@moonrgba.Color] = match m.get("palette") {
        Some(Array(items)) => {
          let out : Array[@moonrgba.Color] = []
          for item in items {
            out.push(color_from_json(item))
          }
          if out.is_empty() {
            base.palette
          } else {
            out
          }
        }
        _ => base.palette
      }
      { background: bg, panel, grid, axis, text, palette, }
    }
    _ => raise SpecError::InvalidValue("invalid theme value")
  }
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
fn series_from_json(j : Json) -> Series raise SpecError {
  match j {
    Object(m) => {
      let name = opt_str(m, "name", "series")
      let mark_s = match m.get("mark") {
        Some(String(s)) => s
        Some(Object(mm)) => opt_str(mm, "type", "line")
        None => opt_str(m, "kind", "line")
        _ => "line"
      }
      let kind = geom_from_str(mark_s)
      let color : @moonrgba.Color? = match m.get("color") {
        Some(Null) | None => None
        Some(c) => Some(color_from_json(c))
      }
      {
        name,
        kind,
        xs: opt_num_arr(m, "xs"),
        ys: opt_num_arr(m, "ys"),
        labels: opt_str_arr(m, "labels"),
        color,
        stroke_width: opt_num(m, "stroke_width", 2.0),
        point_radius: opt_num(m, "point_radius", 4.0),
      }
    }
    _ => raise SpecError::InvalidValue("expected layer object")
  }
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
fn decode_minimal_vegalite(m : Map[String, Json]) -> PlotSpec raise SpecError {
  let mark_s = match m.get("mark") {
    Some(String(s)) => s
    Some(Object(mm)) => opt_str(mm, "type", "line")
    _ => raise SpecError::MissingField("layer or mark")
  }
  let kind = geom_from_str(mark_s)
  let mut x_field = "x"
  let mut y_field = "y"
  let mut x_title = ""
  let mut y_title = ""
  let mut x_scale = Scale::Linear
  let mut y_scale = Scale::Linear
  match m.get("encoding") {
    Some(Object(enc)) => {
      match enc.get("x") {
        Some(Object(xe)) => {
          x_field = opt_str(xe, "field", "x")
          x_title = opt_str(xe, "title", "")
          match xe.get("scale") {
            Some(sj) => x_scale = scale_from_json(sj)
            None => ()
          }
        }
        _ => ()
      }
      match enc.get("y") {
        Some(Object(ye)) => {
          y_field = opt_str(ye, "field", "y")
          y_title = opt_str(ye, "title", "")
          match ye.get("scale") {
            Some(sj) => y_scale = scale_from_json(sj)
            None => ()
          }
        }
        _ => ()
      }
    }
    _ => ()
  }
  let xs : Array[Double] = []
  let ys : Array[Double] = []
  let labels : Array[String] = []
  match m.get("data") {
    Some(Object(dm)) =>
      match dm.get("values") {
        Some(Array(rows)) => {
          let mut idx = 0
          for row in rows {
            match row {
              Object(rm) => {
                match rm.get(x_field) {
                  Some(Number(n, ..)) => xs.push(n)
                  Some(String(s)) => {
                    xs.push(idx.to_double())
                    labels.push(s)
                  }
                  _ => xs.push(idx.to_double())
                }
                match rm.get(y_field) {
                  Some(Number(n, ..)) => ys.push(n)
                  _ => ys.push(0.0)
                }
                idx = idx + 1
              }
              _ => ()
            }
          }
        }
        _ => ()
      }
    _ => ()
  }
  let theme = match m.get("theme") {
    Some(tj) => theme_from_json(tj)
    None => PlotTheme::dark()
  }
  {
    title: opt_str(m, "title", ""),
    subtitle: opt_str(m, "subtitle", ""),
    x_label: opt_str(m, "x_label", x_title),
    y_label: opt_str(m, "y_label", y_title),
    x_scale,
    y_scale,
    theme,
    series: [
      {
        name: opt_str(m, "name", y_field),
        kind,
        xs,
        ys,
        labels,
        color: None,
        stroke_width: 2.0,
        point_radius: 4.0,
      },
    ],
  }
}

///|
/// Decode a `PlotSpec` from either lossless moonplot JSON or minimal Vega-Lite v5 JSON.
pub fn PlotSpec::from_json(raw : Json) -> PlotSpec raise SpecError {
  match raw {
    Object(m) =>
      match m.get("layer") {
        Some(Array(items)) => {
          let series : Array[Series] = Array(capacity=items.length())
          for item in items {
            series.push(series_from_json(item))
          }
          let x_scale = match m.get("x_scale") {
            Some(sj) => scale_from_json(sj)
            None => Scale::Linear
          }
          let y_scale = match m.get("y_scale") {
            Some(sj) => scale_from_json(sj)
            None => Scale::Linear
          }
          let theme = match m.get("theme") {
            Some(tj) => theme_from_json(tj)
            None => PlotTheme::dark()
          }
          {
            title: opt_str(m, "title", ""),
            subtitle: opt_str(m, "subtitle", ""),
            x_label: opt_str(m, "x_label", ""),
            y_label: opt_str(m, "y_label", ""),
            x_scale,
            y_scale,
            theme,
            series,
          }
        }
        _ => decode_minimal_vegalite(m)
      }
    _ => raise SpecError::InvalidJson("expected top-level JSON object")
  }
}

///|
/// Serialise a `PlotSpec` to a compact JSON string.
pub fn PlotSpec::to_json_string(self : PlotSpec) -> String {
  self.to_json().stringify()
}

///|
/// Parse a `PlotSpec` from a Vega-Lite JSON string.
pub fn PlotSpec::from_json_string(text : String) -> PlotSpec raise SpecError {
  let parsed = @json.parse(text) catch {
    e => raise SpecError::InvalidJson(Show::to_string(e))
  }
  PlotSpec::from_json(parsed)
}
