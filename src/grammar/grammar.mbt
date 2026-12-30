// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Fluent ggplot2-style plot specification builder.
pub struct Plot {
  mut title_text : String
  mut subtitle_text : String
  mut x_lbl : String
  mut y_lbl : String
  mut x_sc : @spec.Scale
  mut y_sc : @spec.Scale
  mut th : @spec.PlotTheme
  items : Array[@spec.Series]
}

///|
/// Create an empty `Plot` builder.
pub fn Plot::new(theme~ : @spec.PlotTheme = @spec.PlotTheme::dark()) -> Plot {
  {
    title_text: "",
    subtitle_text: "",
    x_lbl: "",
    y_lbl: "",
    x_sc: @spec.Scale::Linear,
    y_sc: @spec.Scale::Linear,
    th: theme,
    items: [],
  }
}

///|
/// Set the chart title.
pub fn Plot::title(self : Plot, text : String) -> Plot {
  self.title_text = text
  self
}

///|
/// Set the chart subtitle.
pub fn Plot::subtitle(self : Plot, text : String) -> Plot {
  self.subtitle_text = text
  self
}

///|
/// Set the X-axis label.
pub fn Plot::x_label(self : Plot, label : String) -> Plot {
  self.x_lbl = label
  self
}

///|
/// Set the Y-axis label.
pub fn Plot::y_label(self : Plot, label : String) -> Plot {
  self.y_lbl = label
  self
}

///|
/// Override the plot theme.
pub fn Plot::theme(self : Plot, th : @spec.PlotTheme) -> Plot {
  self.th = th
  self
}

///|
/// Set X and Y axis scales.
pub fn Plot::scales(
  self : Plot,
  x~ : @spec.Scale = @spec.Scale::Linear,
  y~ : @spec.Scale = @spec.Scale::Linear,
) -> Plot {
  self.x_sc = x
  self.y_sc = y
  self
}

///|
fn Plot::add_series(
  self : Plot,
  name : String,
  kind : @spec.GeomKind,
  xs : Array[Double],
  ys : Array[Double],
  labels : Array[String],
  color : @moonrgba.Color?,
  stroke_width : Double,
  point_radius : Double,
) -> Plot {
  self.items.push({
    name,
    kind,
    xs,
    ys,
    labels,
    color,
    stroke_width,
    point_radius,
  })
  self
}

///|
/// Add a line series.
pub fn Plot::geom_line(
  self : Plot,
  xs : Array[Double],
  ys : Array[Double],
  name~ : String = "line",
  color? : @moonrgba.Color,
  width~ : Double = 2.0,
) -> Plot {
  self.add_series(name, @spec.GeomKind::Line, xs, ys, [], color, width, 0.0)
}

///|
/// Add a scatter series.
pub fn Plot::geom_scatter(
  self : Plot,
  xs : Array[Double],
  ys : Array[Double],
  name~ : String = "scatter",
  color? : @moonrgba.Color,
  radius~ : Double = 4.0,
) -> Plot {
  self.add_series(name, @spec.GeomKind::Scatter, xs, ys, [], color, 1.0, radius)
}

///|
/// Add a categorical bar series.
pub fn Plot::geom_bar(
  self : Plot,
  labels : Array[String],
  ys : Array[Double],
  name~ : String = "bar",
  color? : @moonrgba.Color,
) -> Plot {
  let xs : Array[Double] = Array(capacity=labels.length())
  for i in 0..<labels.length() {
    xs.push(i.to_double())
  }
  self.add_series(name, @spec.GeomKind::Bar, xs, ys, labels, color, 1.0, 0.0)
}

///|
/// Add a filled area series.
pub fn Plot::geom_area(
  self : Plot,
  xs : Array[Double],
  ys : Array[Double],
  name~ : String = "area",
  color? : @moonrgba.Color,
) -> Plot {
  self.add_series(name, @spec.GeomKind::Area, xs, ys, [], color, 2.0, 0.0)
}

///|
/// Add a binned histogram series from raw samples.
pub fn Plot::geom_hist(
  self : Plot,
  values : Array[Double],
  bins~ : Int32 = 8,
  name~ : String = "hist",
  color? : @moonrgba.Color,
) -> Plot {
  if values.is_empty() {
    return self
  }
  let n_bins = if bins < 1 { 1 } else { bins }
  let mut lo = values[0]
  let mut hi = values[0]
  for v in values {
    if v < lo {
      lo = v
    }
    if v > hi {
      hi = v
    }
  }
  let span = if hi == lo { 1.0 } else { hi - lo }
  let counts = Array::make(n_bins, 0.0)
  for v in values {
    let raw_idx = ((v - lo) / span * n_bins.to_double()).to_int()
    let idx = if raw_idx < 0 {
      0
    } else if raw_idx >= n_bins {
      n_bins - 1
    } else {
      raw_idx
    }
    counts[idx] = counts[idx] + 1.0
  }
  let xs : Array[Double] = Array(capacity=n_bins)
  let labels : Array[String] = Array(capacity=n_bins)
  for i in 0..<n_bins {
    xs.push(i.to_double())
    let edge = lo + span * i.to_double() / n_bins.to_double()
    labels.push("\{edge}")
  }
  self.add_series(
    name,
    @spec.GeomKind::Histogram,
    xs,
    counts,
    labels,
    color,
    1.0,
    0.0,
  )
}

///|
fn scalar_num(s : @col.Scalar) -> Double? {
  match s.as_f64() {
    Some(v) => Some(v)
    None =>
      match s.as_i64() {
        Some(i) => Some(i.to_double())
        None => None
      }
  }
}

///|
/// Append a series directly from a `moondata` `DataFrame`.
pub fn Plot::from_df(
  self : Plot,
  df : @col.DataFrame,
  x~ : String,
  y~ : String,
  kind~ : @spec.GeomKind = @spec.GeomKind::Line,
  name? : String,
) -> Plot raise @col.Refused {
  let sx = df.column(x)
  let sy = df.column(y)
  let n = df.height()
  let xs : Array[Double] = []
  let ys : Array[Double] = []
  let labels : Array[String] = []
  for i in 0..<n {
    match scalar_num(sy.get(i)) {
      Some(yv) => {
        ys.push(yv)
        match scalar_num(sx.get(i)) {
          Some(xv) => xs.push(xv)
          None => {
            xs.push(i.to_double())
            labels.push(sx.get(i).to_display())
          }
        }
      }
      None => ()
    }
  }
  let series_name = match name {
    Some(s) => s
    None => "\{y} vs \{x}"
  }
  self.add_series(series_name, kind, xs, ys, labels, None, 2.0, 4.0)
}

///|
/// Append a 2D series directly from 1-D `@moonvec.NDArray` buffers.
pub fn Plot::from_ndarray(
  self : Plot,
  y : @moonvec.NDArray,
  x? : @moonvec.NDArray,
  kind~ : @spec.GeomKind = @spec.GeomKind::Line,
  name~ : String = "ndarray",
  color? : @moonrgba.Color,
) -> Plot raise @moonvec.Refused {
  if y.ndim() != 1 {
    raise @moonvec.Refused::Domain(
      message="Plot::from_ndarray expects 1-D y array",
    )
  }
  let ys = y.to_doubles()
  let xs : Array[Double] = match x {
    Some(xa) => {
      if xa.ndim() != 1 {
        raise @moonvec.Refused::Domain(
          message="Plot::from_ndarray expects 1-D x array",
        )
      }
      if xa.size() != y.size() {
        raise @moonvec.Refused::ShapeMismatch(want=y.shape(), got=xa.shape())
      }
      xa.to_doubles()
    }
    None => Array::makei(ys.length(), fn(i) { i.to_double() })
  }
  self.add_series(name, kind, xs, ys, [], color, 2.0, 4.0)
}

///|
/// Append a binned histogram series directly from a `@moonvec.NDArray`.
pub fn Plot::geom_hist_ndarray(
  self : Plot,
  values : @moonvec.NDArray,
  bins~ : Int32 = 8,
  name~ : String = "hist",
  color? : @moonrgba.Color,
) -> Plot raise @moonvec.Refused {
  let vals = values.to_doubles()
  self.geom_hist(vals, bins~, name~, color?)
}

///|
/// Append line segments defined by paired start `(x0s, y0s)` and end `(x1s, y1s)` arrays.
pub fn Plot::geom_segment(
  self : Plot,
  x0s : Array[Double],
  y0s : Array[Double],
  x1s : Array[Double],
  y1s : Array[Double],
  name~ : String = "segment",
  color? : @moonrgba.Color,
  width~ : Double = 1.5,
) -> Plot {
  let n = [x0s.length(), y0s.length(), x1s.length(), y1s.length()].fold(
    init=x0s.length(),
    fn(acc, v) { if v < acc { v } else { acc } },
  )
  let xs : Array[Double] = Array(capacity=n * 2)
  let ys : Array[Double] = Array(capacity=n * 2)
  for i in 0..<n {
    xs.push(x0s[i])
    ys.push(y0s[i])
    xs.push(x1s[i])
    ys.push(y1s[i])
  }
  self.add_series(name, @spec.GeomKind::Segment, xs, ys, [], color, width, 0.0)
}

///|
/// Append text annotations at `(xs[i], ys[i])`.
pub fn Plot::geom_text(
  self : Plot,
  xs : Array[Double],
  ys : Array[Double],
  texts : Array[String],
  name~ : String = "text",
  color? : @moonrgba.Color,
  size~ : Double = 10.0,
) -> Plot {
  self.add_series(name, @spec.GeomKind::Text, xs, ys, texts, color, 1.0, size)
}

///|
/// Append collision-free repelled text annotations with optional leader lines.
pub fn Plot::geom_text_repel(
  self : Plot,
  xs : Array[Double],
  ys : Array[Double],
  texts : Array[String],
  name~ : String = "text_repel",
  color? : @moonrgba.Color,
  size~ : Double = 10.0,
) -> Plot {
  // stroke_width == 0.0 signals the renderer to run `place_labels` repulsion.
  self.add_series(name, @spec.GeomKind::Text, xs, ys, texts, color, 0.0, size)
}

///|
/// Append a custom open-extension mark layer implementing `@spec.MarkRenderer`.
pub fn Plot::layer_custom(
  self : Plot,
  renderer : &@spec.MarkRenderer,
  xs : Array[Double],
  ys : Array[Double],
  labels~ : Array[String] = [],
  name? : String,
  color? : @moonrgba.Color,
  width~ : Double = 1.5,
  radius~ : Double = 4.0,
) -> Plot {
  let series_name = match name {
    Some(s) => s
    None => renderer.mark_id()
  }
  self.add_series(
    series_name,
    @spec.GeomKind::Custom(renderer),
    xs,
    ys,
    labels,
    color,
    width,
    radius,
  )
}

///|
/// Append a series after applying a custom `@spec.StatTransform`.
pub fn Plot::stat_custom(
  self : Plot,
  transform : &@spec.StatTransform,
  xs : Array[Double],
  ys : Array[Double],
  kind~ : @spec.GeomKind = @spec.GeomKind::Line,
  labels~ : Array[String] = [],
  name? : String,
  color? : @moonrgba.Color,
) -> Plot {
  let (tx, ty, tl) = transform.apply(xs, ys, labels)
  let series_name = match name {
    Some(s) => s
    None => transform.stat_id()
  }
  self.add_series(series_name, kind, tx, ty, tl, color, 2.0, 4.0)
}

///|
/// Freeze the builder into an immutable `@spec.PlotSpec`.
pub fn Plot::spec(self : Plot) -> @spec.PlotSpec {
  {
    title: self.title_text,
    subtitle: self.subtitle_text,
    x_label: self.x_lbl,
    y_label: self.y_lbl,
    x_scale: self.x_sc,
    y_scale: self.y_sc,
    theme: self.th,
    series: self.items,
  }
}
