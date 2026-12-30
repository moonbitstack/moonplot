// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn check_json_depth(
  j : Json,
  depth : Int32,
  max_depth : Int32,
) -> Unit raise SpecError {
  if depth > max_depth {
    raise SpecError::LimitExceeded(
      "JSON nesting depth exceeds limit \{max_depth}",
    )
  }
  match j {
    Array(items) =>
      for item in items {
        check_json_depth(item, depth + 1, max_depth)
      }
    Object(m) =>
      for _, v in m {
        check_json_depth(v, depth + 1, max_depth)
      }
    _ => ()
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
        "quantile" => Scale::Quantile([])
        "threshold" => Scale::Threshold([])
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
        "quantile" => Scale::Quantile(opt_num_arr(m, "domain"))
        "threshold" => Scale::Threshold(opt_num_arr(m, "domain"))
        _ => raise SpecError::InvalidValue("unknown scale type: \{t}")
      }
    }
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
fn series_from_json(j : Json, limits : PlotLimits) -> Series raise SpecError {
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
      let xs = opt_num_arr(m, "xs")
      let ys = opt_num_arr(m, "ys")
      if xs.length() > limits.max_points || ys.length() > limits.max_points {
        raise SpecError::LimitExceeded(
          "series point count exceeds limit \{limits.max_points}",
        )
      }
      let labels = opt_str_arr(m, "labels")
      if labels.length() > limits.max_labels {
        raise SpecError::LimitExceeded(
          "series label count exceeds limit \{limits.max_labels}",
        )
      }
      let color : @moonrgba.Color? = match m.get("color") {
        Some(Null) | None => None
        Some(c) => Some(color_from_json(c))
      }
      {
        name,
        kind,
        xs,
        ys,
        labels,
        color,
        stroke_width: opt_num(m, "stroke_width", 2.0),
        point_radius: opt_num(m, "point_radius", 4.0),
      }
    }
    _ => raise SpecError::InvalidValue("expected layer object")
  }
}

///|
fn decode_minimal_vegalite(
  m : Map[String, Json],
  limits : PlotLimits,
) -> PlotSpec raise SpecError {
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
          if rows.length() > limits.max_points {
            raise SpecError::LimitExceeded(
              "data row count exceeds limit \{limits.max_points}",
            )
          }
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
/// Decode a `PlotSpec` from JSON enforcing `limits` against DoS payloads.
pub fn PlotSpec::from_json_with_limits(
  raw : Json,
  limits : PlotLimits,
) -> PlotSpec raise SpecError {
  check_json_depth(raw, 0, limits.max_json_depth)
  match raw {
    Object(m) =>
      match m.get("layer") {
        Some(Array(items)) => {
          if items.length() > limits.max_series {
            raise SpecError::LimitExceeded(
              "layer count exceeds limit \{limits.max_series}",
            )
          }
          let series : Array[Series] = Array(capacity=items.length())
          for item in items {
            series.push(series_from_json(item, limits))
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
        _ => decode_minimal_vegalite(m, limits)
      }
    _ => raise SpecError::InvalidJson("expected top-level JSON object")
  }
}

///|
/// Decode a `PlotSpec` from either lossless moonplot JSON or minimal Vega-Lite v5 JSON.
pub fn PlotSpec::from_json(raw : Json) -> PlotSpec raise SpecError {
  PlotSpec::from_json_with_limits(raw, PlotLimits::default())
}

///|
/// Parse a `PlotSpec` from a Vega-Lite JSON string with explicit `PlotLimits`.
pub fn PlotSpec::from_json_string_with_limits(
  text : String,
  limits : PlotLimits,
) -> PlotSpec raise SpecError {
  let parsed = @json.parse(text) catch {
    e => raise SpecError::InvalidJson(Show::to_string(e))
  }
  PlotSpec::from_json_with_limits(parsed, limits)
}

///|
/// Parse a `PlotSpec` from a Vega-Lite JSON string.
pub fn PlotSpec::from_json_string(text : String) -> PlotSpec raise SpecError {
  PlotSpec::from_json_string_with_limits(text, PlotLimits::default())
}

///|
/// Decode a Vega-Lite `hconcat` or `vconcat` JSON array into child `PlotSpec` panels.
pub fn PlotSpec::from_concat_json(
  raw : Json,
  limits~ : PlotLimits = PlotLimits::default(),
) -> Array[PlotSpec] raise SpecError {
  check_json_depth(raw, 0, limits.max_json_depth)
  match raw {
    Object(m) => {
      let arr = match (m.get("hconcat"), m.get("vconcat")) {
        (Some(Array(xs)), _) | (_, Some(Array(xs))) => xs
        _ => raise SpecError::MissingField("hconcat or vconcat")
      }
      if arr.length() > limits.max_series {
        raise SpecError::LimitExceeded(
          "concat panel count exceeds limit \{limits.max_series}",
        )
      }
      let out : Array[PlotSpec] = Array(capacity=arr.length())
      for item in arr {
        out.push(PlotSpec::from_json_with_limits(item, limits))
      }
      out
    }
    _ => raise SpecError::InvalidJson("expected top-level JSON object")
  }
}
