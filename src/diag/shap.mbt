// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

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
