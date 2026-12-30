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
  let xs : Array[Double] = []
  let ys : Array[Double] = []
  let cell_labels : Array[String] = []
  for r in 0..<rows {
    let row = matrix[r]
    let mut row_sum = 0.0
    for v in row {
      row_sum = row_sum + v
    }
    for c in 0..<row.length() {
      let v = if normalize && row_sum > 0.0 { row[c] / row_sum } else { row[c] }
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
  }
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
