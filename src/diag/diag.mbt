// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Build an ROC or Precision-Recall diagnostic curve with reference baseline.
pub fn plot_roc_pr(
  xs : Array[Double],
  ys : Array[Double],
  auc? : Double,
  precision_recall~ : Bool = false,
  title~ : String = "ROC Curve",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> @spec.PlotSpec {
  let base_color = theme.axis
  let curve_color = theme.palette[0]
  let mut p = @grammar.Plot::new(theme~)
    .title(title)
    .x_label(if precision_recall { "Recall" } else { "False Positive Rate" })
    .y_label(if precision_recall { "Precision" } else { "True Positive Rate" })
  match auc {
    Some(a) => {
      let rounded = (a * 10000.0).round() / 10000.0
      let metric = if precision_recall { "AP" } else { "AUC" }
      p = p.subtitle("\{metric} = \{rounded}")
    }
    None => ()
  }
  if precision_recall {
    let floor_y = if ys.is_empty() { 0.5 } else { ys[ys.length() - 1] }
    p = p.geom_line(
      [0.0, 1.0],
      [floor_y, floor_y],
      name="baseline",
      color=base_color,
      width=1.0,
    )
  } else {
    p = p.geom_line(
      [0.0, 1.0],
      [0.0, 1.0],
      name="chance",
      color=base_color,
      width=1.0,
    )
  }
  p = p.geom_area(
    xs,
    ys,
    name=if precision_recall { "PR" } else { "ROC" },
    color=curve_color,
  )
  p.spec()
}

///|
/// Build an annotated confusion-matrix heatmap with optional row normalisation.
pub fn plot_confusion(
  matrix : Array[Array[Double]],
  labels~ : Array[String] = [],
  normalize~ : Bool = false,
  title~ : String = "Confusion Matrix",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> @spec.PlotSpec {
  let rows = matrix.length()
  let disp : Array[Array[Double]] = Array(capacity=rows)
  let xs : Array[Double] = []
  let ys : Array[Double] = []
  let cell_labels : Array[String] = []
  for r in 0..<rows {
    let row = matrix[r]
    let mut row_sum = 0.0
    for v in row {
      row_sum = row_sum + v
    }
    let out_row : Array[Double] = Array(capacity=row.length())
    for c in 0..<row.length() {
      let v = if normalize && row_sum > 0.0 { row[c] / row_sum } else { row[c] }
      out_row.push(v)
      xs.push(c.to_double())
      ys.push(r.to_double())
      if normalize && row_sum > 0.0 {
        let pct = (v * 1000.0).round() / 10.0
        cell_labels.push("\{v}|\{pct}%")
      } else {
        let rounded = v.round()
        if (v - rounded).abs() < 1.0e-9 {
          cell_labels.push("\{v}|\{rounded.to_int64()}")
        } else {
          let s = (v * 100.0).round() / 100.0
          cell_labels.push("\{v}|\{s}")
        }
      }
    }
    disp.push(out_row)
  }
  ignore(disp)
  let sc = if labels.is_empty() {
    @spec.Scale::Linear
  } else {
    @spec.Scale::Band(labels)
  }
  {
    title,
    subtitle: if normalize {
      "row-normalized"
    } else {
      "counts"
    },
    x_label: "Predicted",
    y_label: "Actual",
    x_scale: sc,
    y_scale: sc,
    theme,
    series: [
      {
        name: "confusion",
        kind: @spec.GeomKind::Heatmap,
        xs,
        ys,
        labels: cell_labels,
        color: None,
        stroke_width: 1.0,
        point_radius: 0.0,
      },
    ],
  }
}

///|
/// Build a probability calibration reliability diagram against the ideal diagonal.
pub fn plot_calibration(
  mean_predicted : Array[Double],
  fraction_positive : Array[Double],
  title~ : String = "Calibration Curve",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> @spec.PlotSpec {
  @grammar.Plot::new(theme~)
  .title(title)
  .x_label("Mean Predicted Probability")
  .y_label("Fraction of Positives")
  .geom_line(
    [0.0, 1.0],
    [0.0, 1.0],
    name="perfectly calibrated",
    color=theme.axis,
    width=1.0,
  )
  .geom_line(
    mean_predicted,
    fraction_positive,
    name="model",
    color=theme.palette[0],
    width=2.0,
  )
  .geom_scatter(
    mean_predicted,
    fraction_positive,
    name="bins",
    color=theme.palette[0],
    radius=4.0,
  )
  .spec()
}

///|
/// Build a Kaplan-Meier survival step curve with optional confidence ribbon and censoring ticks.
pub fn plot_survival(
  times : Array[Double],
  survival_prob : Array[Double],
  lower_ci? : Array[Double],
  upper_ci? : Array[Double],
  censored_times~ : Array[Double] = [],
  title~ : String = "Survival Curve",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> @spec.PlotSpec {
  let n = if times.length() < survival_prob.length() {
    times.length()
  } else {
    survival_prob.length()
  }
  let sxs : Array[Double] = []
  let sys : Array[Double] = []
  for i in 0..<n {
    if i > 0 {
      sxs.push(times[i])
      sys.push(survival_prob[i - 1])
    }
    sxs.push(times[i])
    sys.push(survival_prob[i])
  }
  let mut p = @grammar.Plot::new(theme~)
    .title(title)
    .x_label("Time")
    .y_label("Survival Probability")
  match (lower_ci, upper_ci) {
    (Some(lo), Some(hi)) =>
      p = p.geom_ribbon(
        times,
        lo,
        hi,
        name="95% CI",
        color=theme.palette[0].with_alpha(0.22),
      )
    _ => ()
  }
  p = p.geom_line(sxs, sys, name="KM", color=theme.palette[0], width=2.0)
  if !censored_times.is_empty() && n > 0 {
    let cx0 : Array[Double] = []
    let cy0 : Array[Double] = []
    let cx1 : Array[Double] = []
    let cy1 : Array[Double] = []
    for ct in censored_times {
      let mut prob = survival_prob[0]
      for i in 0..<n {
        if times[i] <= ct {
          prob = survival_prob[i]
        }
      }
      cx0.push(ct)
      cy0.push(prob - 0.025)
      cx1.push(ct)
      cy1.push(prob + 0.025)
    }
    p = p.geom_segment(
      cx0,
      cy0,
      cx1,
      cy1,
      name="censored",
      color=theme.palette[1],
      width=1.5,
    )
  }
  p.spec()
}

///|
/// Single feature attribution entry for a SHAP-style waterfall plot.
#derive(Debug)
pub(all) struct WaterfallItem {
  feature : String
  delta : Double
}

///|
/// Create a `WaterfallItem`.
pub fn WaterfallItem::new(feature : String, delta : Double) -> WaterfallItem {
  { feature, delta, }
}

///|
/// Build a feature-importance bar chart sorted descending, with optional error bars.
pub fn plot_feature_importance(
  features : Array[String],
  importances : Array[Double],
  errors? : Array[Double],
  title~ : String = "Feature Importance",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> @spec.PlotSpec {
  let n = if features.length() < importances.length() {
    features.length()
  } else {
    importances.length()
  }
  let order : Array[Int32] = Array::makei(n, fn(i) { i })
  order.sort_by(fn(a, b) {
    if importances[b] > importances[a] {
      1
    } else if importances[b] < importances[a] {
      -1
    } else {
      0
    }
  })
  let s_labels : Array[String] = Array(capacity=n)
  let s_vals : Array[Double] = Array(capacity=n)
  let s_xs : Array[Double] = Array(capacity=n)
  let s_errs : Array[Double] = Array(capacity=n)
  for i in 0..<n {
    let idx = order[i]
    s_labels.push(features[idx])
    s_vals.push(importances[idx])
    s_xs.push(i.to_double())
    match errors {
      Some(es) => s_errs.push(if idx < es.length() { es[idx] } else { 0.0 })
      None => ()
    }
  }
  let mut p = @grammar.Plot::new(theme~)
    .title(title)
    .y_label("Importance")
    .geom_bar(s_labels, s_vals, name="importance", color=theme.palette[0])
  match errors {
    Some(_) =>
      p = p.geom_errorbar(
        s_xs,
        s_vals,
        s_errs,
        s_errs,
        name="std",
        color=theme.text,
      )
    None => ()
  }
  p.spec()
}

///|
/// Build a single-sample additive attribution waterfall from `base_value` to final prediction.
/// Emits exact cumulative step vertices in series `"cumulative"` so endpoint sums are directly inspectable.
pub fn plot_waterfall(
  base_value : Double,
  items : Array[WaterfallItem],
  title~ : String = "Attribution Waterfall",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> @spec.PlotSpec {
  let labels : Array[String] = ["base"]
  let cum_xs : Array[Double] = [0.0]
  let cum_ys : Array[Double] = [base_value]
  let pos_x0 : Array[Double] = []
  let pos_y0 : Array[Double] = []
  let pos_x1 : Array[Double] = []
  let pos_y1 : Array[Double] = []
  let neg_x0 : Array[Double] = []
  let neg_y0 : Array[Double] = []
  let neg_x1 : Array[Double] = []
  let neg_y1 : Array[Double] = []
  let mut cur = base_value
  for i in 0..<items.length() {
    let item = items[i]
    let next = cur + item.delta
    let x = (i + 1).to_double()
    labels.push(item.feature)
    cum_xs.push(x)
    cum_ys.push(next)
    if item.delta >= 0.0 {
      pos_x0.push(x)
      pos_y0.push(cur)
      pos_x1.push(x)
      pos_y1.push(next)
    } else {
      neg_x0.push(x)
      neg_y0.push(cur)
      neg_x1.push(x)
      neg_y1.push(next)
    }
    cur = next
  }
  let mut p = @grammar.Plot::new(theme~)
    .title(title)
    .subtitle("base=\{base_value} -> final=\{cur}")
    .y_label("Prediction")
    .scales(x=@spec.Scale::Band(labels))
    .geom_line(cum_xs, cum_ys, name="cumulative", color=theme.axis, width=1.2)
  if !pos_x0.is_empty() {
    p = p.geom_segment(
      pos_x0,
      pos_y0,
      pos_x1,
      pos_y1,
      name="positive",
      color=@moonrgba.Color::rgb(225, 29, 72),
      width=6.0,
    )
  }
  if !neg_x0.is_empty() {
    p = p.geom_segment(
      neg_x0,
      neg_y0,
      neg_x1,
      neg_y1,
      name="negative",
      color=@moonrgba.Color::rgb(37, 99, 235),
      width=6.0,
    )
  }
  p
  .geom_scatter(cum_xs, cum_ys, name="steps", color=theme.text, radius=3.5)
  .spec()
}

///|
/// Build a SHAP-style beeswarm distribution scatter coloured by normalised feature value.
pub fn plot_beeswarm(
  features : Array[String],
  shap_values : Array[Array[Double]],
  feature_values~ : Array[Array[Double]] = [],
  title~ : String = "SHAP Beeswarm",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> @spec.PlotSpec {
  let pal = @spec.ColorPalette::Coolwarm
  let mut p = @grammar.Plot::new(theme~)
    .title(title)
    .x_label("SHAP value")
    .scales(y=@spec.Scale::Band(features))
  let n_feat = if features.length() < shap_values.length() {
    features.length()
  } else {
    shap_values.length()
  }
  for fi in 0..<n_feat {
    let sv = shap_values[fi]
    let fv = if fi < feature_values.length() { feature_values[fi] } else { [] }
    let mut f_lo = 0.0
    let mut f_hi = 1.0
    if !fv.is_empty() {
      f_lo = fv[0]
      f_hi = fv[0]
      for v in fv {
        if v < f_lo {
          f_lo = v
        }
        if v > f_hi {
          f_hi = v
        }
      }
    }
    let f_span = if f_hi > f_lo { f_hi - f_lo } else { 1.0 }
    // Deterministic low/mid/high buckets so each colour bin renders cleanly in SVG.
    let lo_xs : Array[Double] = []
    let lo_ys : Array[Double] = []
    let hi_xs : Array[Double] = []
    let hi_ys : Array[Double] = []
    for j in 0..<sv.length() {
      let jitter = ((j % 7).to_double() - 3.0) * 0.06
      let norm = if j < fv.length() { (fv[j] - f_lo) / f_span } else { 0.5 }
      if norm >= 0.5 {
        hi_xs.push(sv[j])
        hi_ys.push(fi.to_double() + jitter)
      } else {
        lo_xs.push(sv[j])
        lo_ys.push(fi.to_double() + jitter)
      }
    }
    if !lo_xs.is_empty() {
      p = p.geom_scatter(
        lo_xs,
        lo_ys,
        name="\{features[fi]} low",
        color=pal.sample(0.15),
        radius=3.0,
      )
    }
    if !hi_xs.is_empty() {
      p = p.geom_scatter(
        hi_xs,
        hi_ys,
        name="\{features[fi]} high",
        color=pal.sample(0.85),
        radius=3.0,
      )
    }
  }
  p.spec()
}

///|
/// Build a Partial Dependence Plot (PDP) showing mean model response across a feature grid.
pub fn plot_pdp(
  grid_values : Array[Double],
  avg_predictions : Array[Double],
  feature_name~ : String = "feature",
  title~ : String = "Partial Dependence",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> @spec.PlotSpec {
  @grammar.Plot::new(theme~)
  .title(title)
  .x_label(feature_name)
  .y_label("Predicted Response")
  .geom_area(grid_values, avg_predictions, name="PDP", color=theme.palette[0])
  .geom_scatter(
    grid_values,
    avg_predictions,
    name="grid",
    color=theme.palette[0],
    radius=3.0,
  )
  .spec()
}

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
  let mut t0 = spans[0].start_ms
  for s in spans {
    if s.start_ms < t0 {
      t0 = s.start_ms
    }
  }
  let x0s : Array[Double] = Array(capacity=n)
  let y0s : Array[Double] = Array(capacity=n)
  let x1s : Array[Double] = Array(capacity=n)
  let y1s : Array[Double] = Array(capacity=n)
  let lbl_xs : Array[Double] = []
  let lbl_ys : Array[Double] = []
  let lbl_texts : Array[String] = []
  for i in 0..<n {
    let s = spans[i]
    let rel_start = s.start_ms - t0
    let dur = if s.duration_ms > 0.0 { s.duration_ms } else { 0.0 }
    let lane = (n - 1 - i).to_double()
    x0s.push(rel_start)
    y0s.push(lane)
    x1s.push(rel_start + dur)
    y1s.push(lane)
    if n <= 40 {
      lbl_xs.push(rel_start)
      lbl_ys.push(lane)
      lbl_texts.push(s.name)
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
