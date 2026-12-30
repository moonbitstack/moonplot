// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Build a normalised high-dimensional parallel-coordinates plot for HPO trials.
pub fn plot_parallel_coords(
  dim_names : Array[String],
  rows : Array[Array[Double]],
  highlight_index? : Int32,
  title~ : String = "Parallel Coordinates",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> @spec.PlotSpec {
  let d = dim_names.length()
  let mut p = @grammar.Plot::new(theme~)
    .title(title)
    .y_label("Normalized [0, 1]")
    .scales(x=@spec.Scale::Band(dim_names))
  if d == 0 || rows.is_empty() {
    return p.spec()
  }
  let mins : Array[Double] = Array::make(d, 0.0)
  let maxs : Array[Double] = Array::make(d, 1.0)
  for j in 0..<d {
    let mut has = false
    for row in rows {
      if j < row.length() {
        let v = row[j]
        if !has {
          mins[j] = v
          maxs[j] = v
          has = true
        } else {
          if v < mins[j] {
            mins[j] = v
          }
          if v > maxs[j] {
            maxs[j] = v
          }
        }
      }
    }
  }
  let xs : Array[Double] = Array::makei(d, fn(j) { j.to_double() })
  let pal = @spec.ColorPalette::Viridis
  for ri in 0..<rows.length() {
    let row = rows[ri]
    let ys : Array[Double] = Array(capacity=d)
    for j in 0..<d {
      let span = maxs[j] - mins[j]
      let v = if j < row.length() { row[j] } else { mins[j] }
      ys.push(if span > 0.0 { (v - mins[j]) / span } else { 0.5 })
    }
    let is_hi = match highlight_index {
      Some(idx) => ri == idx
      None => false
    }
    let col = if is_hi {
      theme.palette[1]
    } else {
      let t = if rows.length() > 1 {
        ri.to_double() / (rows.length() - 1).to_double()
      } else {
        0.5
      }
      pal.sample(t).with_alpha(0.65)
    }
    p = p.geom_line(
      xs,
      ys,
      name="trial_\{ri}",
      color=col,
      width=if is_hi { 3.0 } else { 1.4 },
    )
  }
  p.spec()
}

///|
/// Build a 2D multi-objective Pareto frontier plot, highlighting non-dominated solutions.
pub fn plot_pareto(
  xs : Array[Double],
  ys : Array[Double],
  x_label~ : String = "Objective 1",
  y_label~ : String = "Objective 2",
  minimize_x~ : Bool = true,
  minimize_y~ : Bool = true,
  title~ : String = "Pareto Frontier",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> @spec.PlotSpec {
  let n = if xs.length() < ys.length() { xs.length() } else { ys.length() }
  let frontier_idx : Array[Int32] = []
  for i in 0..<n {
    let mut dominated = false
    for j in 0..<n {
      if i == j {
        continue
      }
      let better_or_eq_x = if minimize_x {
        xs[j] <= xs[i]
      } else {
        xs[j] >= xs[i]
      }
      let better_or_eq_y = if minimize_y {
        ys[j] <= ys[i]
      } else {
        ys[j] >= ys[i]
      }
      let strict_x = if minimize_x { xs[j] < xs[i] } else { xs[j] > xs[i] }
      let strict_y = if minimize_y { ys[j] < ys[i] } else { ys[j] > ys[i] }
      if better_or_eq_x && better_or_eq_y && (strict_x || strict_y) {
        dominated = true
        break
      }
    }
    if !dominated {
      frontier_idx.push(i)
    }
  }
  frontier_idx.sort_by(fn(a, b) {
    if xs[a] < xs[b] {
      -1
    } else if xs[a] > xs[b] {
      1
    } else {
      0
    }
  })
  let fxs : Array[Double] = Array(capacity=frontier_idx.length())
  let fys : Array[Double] = Array(capacity=frontier_idx.length())
  for i in frontier_idx {
    fxs.push(xs[i])
    fys.push(ys[i])
  }
  @grammar.Plot::new(theme~)
  .title(title)
  .x_label(x_label)
  .y_label(y_label)
  .geom_scatter(
    xs,
    ys,
    name="dominated",
    color=theme.axis.with_alpha(0.55),
    radius=3.5,
  )
  .geom_line(
    fxs,
    fys,
    name="pareto_frontier",
    color=theme.palette[0],
    width=2.0,
  )
  .geom_scatter(
    fxs,
    fys,
    name="frontier_points",
    color=theme.palette[1],
    radius=4.5,
  )
  .spec()
}

///|
/// Build a multi-series training monitor plot with optional base-10 log Y scale.
pub fn plot_training_curves(
  steps : Array[Double],
  curves : Array[(String, Array[Double])],
  log_y~ : Bool = false,
  title~ : String = "Training Metrics",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> @spec.PlotSpec {
  let mut p = @grammar.Plot::new(theme~)
    .title(title)
    .x_label("Step")
    .y_label(if log_y { "Value (log10)" } else { "Value" })
    .scales(y=if log_y { @spec.Scale::Log10 } else { @spec.Scale::Linear })
  let pal = @spec.ColorPalette::Tab10
  for i in 0..<curves.length() {
    let (lbl, ys) = curves[i]
    p = p.geom_line(
      steps,
      ys,
      name=lbl,
      color=pal.sample(i.to_double() / 9.0),
      width=2.0,
    )
  }
  p.spec()
}

///|
/// OpenTelemetry-compatible span record for agent/LLM execution waterfall charts.
#derive(Debug)
pub(all) struct SpanRecord {
  name : String
  start_ms : Double
  duration_ms : Double
  depth : Int32
  service : String
}

///|
/// Construct a `SpanRecord`.
pub fn SpanRecord::new(
  name : String,
  start_ms : Double,
  duration_ms : Double,
  depth~ : Int32 = 0,
  service~ : String = "",
) -> SpanRecord {
  { name, start_ms, duration_ms, depth, service, }
}

///|
/// Interactive pick metadata emitted alongside `plot_span_waterfall` for drill-down.
#derive(Debug)
pub(all) struct SpanPickMeta {
  /// Zero-based span index.
  index : Int32
  /// Vertical lane assigned to the span.
  lane : Double
  /// Start time relative to the trace origin in milliseconds.
  rel_start_ms : Double
  /// Span duration in milliseconds.
  duration_ms : Double
  /// Span name.
  name : String
  /// Service name.
  service : String
  /// Call nesting depth.
  depth : Int32
}

///|
/// Compute interactive pick metadata for an array of spans.
pub fn span_pick_meta(spans : Array[SpanRecord]) -> Array[SpanPickMeta] {
  let n = spans.length()
  if n == 0 {
    return []
  }
  let mut t0 = spans[0].start_ms
  for s in spans {
    if s.start_ms < t0 {
      t0 = s.start_ms
    }
  }
  let out : Array[SpanPickMeta] = Array(capacity=n)
  for i in 0..<n {
    let s = spans[i]
    let dur = if s.duration_ms > 0.0 { s.duration_ms } else { 0.0 }
    out.push({
      index: i,
      lane: (n - 1 - i).to_double(),
      rel_start_ms: s.start_ms - t0,
      duration_ms: dur,
      name: s.name,
      service: s.service,
      depth: s.depth,
    })
  }
  out
}

///|
/// Build a non-overlapping OpenTelemetry trace flame/waterfall Gantt chart.
/// Every span occupies its own unique vertical lane `y = n - 1 - i` and starts relative to `min(start_ms)`.
pub fn plot_span_waterfall(
  spans : Array[SpanRecord],
  title~ : String = "Trace Span Waterfall",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> @spec.PlotSpec {
  let n = spans.length()
  let mut p = @grammar.Plot::new(theme~)
    .title(title)
    .x_label("Elapsed (ms)")
    .y_label("Span")
  if n == 0 {
    return p.spec()
  }
  let meta = span_pick_meta(spans)
  let x0s : Array[Double] = Array(capacity=n)
  let y0s : Array[Double] = Array(capacity=n)
  let x1s : Array[Double] = Array(capacity=n)
  let y1s : Array[Double] = Array(capacity=n)
  let lbl_xs : Array[Double] = []
  let lbl_ys : Array[Double] = []
  let lbl_texts : Array[String] = []
  for m in meta {
    x0s.push(m.rel_start_ms)
    y0s.push(m.lane)
    x1s.push(m.rel_start_ms + m.duration_ms)
    y1s.push(m.lane)
    if n <= 40 {
      lbl_xs.push(m.rel_start_ms)
      lbl_ys.push(m.lane)
      lbl_texts.push(m.name)
    }
  }
  p = p
    .subtitle("\{n} spans")
    .geom_segment(
      x0s,
      y0s,
      x1s,
      y1s,
      name="spans",
      color=theme.palette[0],
      width=if n > 200 { 1.0 } else { 4.0 },
    )
  if !lbl_texts.is_empty() {
    p = p.geom_text(
      lbl_xs,
      lbl_ys,
      lbl_texts,
      name="labels",
      color=theme.text,
      size=9.0,
    )
  }
  p.spec()
}

///|
/// Interactive pick metadata emitted alongside `plot_parallel_coords` for drill-down.
#derive(Debug)
pub(all) struct ParcoordsPickMeta {
  /// Zero-based trial/row index.
  row_index : Int32
  /// Raw dimension values for the row.
  raw_values : Array[Double]
  /// Normalised `[0, 1]` values aligned to `dim_names`.
  norm_values : Array[Double]
  /// Axis dimension names.
  dim_names : Array[String]
}

///|
/// Compute interactive pick metadata for parallel-coordinates rows.
pub fn parcoords_pick_meta(
  dim_names : Array[String],
  rows : Array[Array[Double]],
) -> Array[ParcoordsPickMeta] {
  let d = dim_names.length()
  if d == 0 || rows.is_empty() {
    return []
  }
  let mins : Array[Double] = Array::make(d, 0.0)
  let maxs : Array[Double] = Array::make(d, 1.0)
  for j in 0..<d {
    let mut has = false
    for row in rows {
      if j < row.length() {
        let v = row[j]
        if !has {
          mins[j] = v
          maxs[j] = v
          has = true
        } else {
          if v < mins[j] {
            mins[j] = v
          }
          if v > maxs[j] {
            maxs[j] = v
          }
        }
      }
    }
  }
  let out : Array[ParcoordsPickMeta] = Array(capacity=rows.length())
  for ri in 0..<rows.length() {
    let row = rows[ri]
    let raw_values : Array[Double] = Array(capacity=d)
    let norm_values : Array[Double] = Array(capacity=d)
    for j in 0..<d {
      let v = if j < row.length() { row[j] } else { mins[j] }
      let span = maxs[j] - mins[j]
      raw_values.push(v)
      norm_values.push(if span > 0.0 { (v - mins[j]) / span } else { 0.5 })
    }
    out.push({ row_index: ri, raw_values, norm_values, dim_names, })
  }
  out
}
