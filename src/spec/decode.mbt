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
fn theme_from_json(j : Json) -> PlotTheme raise SpecError {
  match j {
    String("light") => PlotTheme::light()
    String("dark") => PlotTheme::dark()
    Object(m) => {
      let base = PlotTheme::dark()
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
      {
        background: opt_color(m, "background", base.background),
        panel: opt_color(m, "panel", base.panel),
        grid: opt_color(m, "grid", base.grid),
        axis: opt_color(m, "axis", base.axis),
        text: opt_color(m, "text", base.text),
        palette,
      }
    }
    _ => raise SpecError::InvalidValue("invalid theme value")
  }
}

///|
fn mark_str(m : Map[String, Json], fallback : String) -> String {
  match m.get("mark") {
    Some(String(s)) => s
    Some(Object(mm)) => opt_str(mm, "type", "line")
    _ => fallback
  }
}

///|
fn series_from_json(j : Json, limits : PlotLimits) -> Series raise SpecError {
  match j {
    Object(m) => {
      let kind = geom_from_str(mark_str(m, opt_str(m, "kind", "line")))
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
        name: opt_str(m, "name", "series"),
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
fn decode_axis(
  enc : Map[String, Json],
  key : String,
  def_field : String,
) -> (String, String, Scale) raise SpecError {
  match enc.get(key) {
    Some(Object(ax)) => {
      let sc = match ax.get("scale") {
        Some(sj) => scale_from_json(sj)
        None => Scale::Linear
      }
      (opt_str(ax, "field", def_field), opt_str(ax, "title", ""), sc)
    }
    _ => (def_field, "", Scale::Linear)
  }
}

///|
fn decode_minimal_vegalite(
  m : Map[String, Json],
  limits : PlotLimits,
) -> PlotSpec raise SpecError {
  if !m.contains("mark") {
    raise SpecError::MissingField("layer or mark")
  }
  let kind = geom_from_str(mark_str(m, "line"))
  let (x_field, x_title, x_scale) = match m.get("encoding") {
    Some(Object(enc)) => decode_axis(enc, "x", "x")
    _ => ("x", "", Scale::Linear)
  }
  let (y_field, y_title, y_scale) = match m.get("encoding") {
    Some(Object(enc)) => decode_axis(enc, "y", "y")
    _ => ("y", "", Scale::Linear)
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
          for idx, row in rows {
            if row is Object(rm) {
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
  let parsed = @moonjson.loads(text, flavor=@moonjson.strict) catch {
    e => raise SpecError::InvalidJson(e.message())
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

///|
/// Decode a Vega-Lite `facet` JSON document into `(field, labels, panels)`.
pub fn PlotSpec::from_facet_json(
  raw : Json,
  limits~ : PlotLimits = PlotLimits::default(),
) -> (String, Array[String], Array[PlotSpec]) raise SpecError {
  check_json_depth(raw, 0, limits.max_json_depth)
  match raw {
    Object(m) => {
      let field = match m.get("facet") {
        Some(Object(fm)) => opt_str(fm, "field", "")
        _ => raise SpecError::MissingField("facet")
      }
      let items = match m.get("panels") {
        Some(Array(xs)) => xs
        _ => raise SpecError::MissingField("panels")
      }
      if items.length() > limits.max_series {
        raise SpecError::LimitExceeded(
          "facet panel count exceeds limit \{limits.max_series}",
        )
      }
      let labels : Array[String] = Array(capacity=items.length())
      let specs : Array[PlotSpec] = Array(capacity=items.length())
      for item in items {
        match item {
          Object(pm) => {
            labels.push(opt_str(pm, "label", ""))
            match pm.get("spec") {
              Some(sj) =>
                specs.push(PlotSpec::from_json_with_limits(sj, limits))
              None => raise SpecError::MissingField("spec")
            }
          }
          _ => raise SpecError::InvalidValue("expected facet panel object")
        }
      }
      (field, labels, specs)
    }
    _ => raise SpecError::InvalidJson("expected top-level JSON object")
  }
}
