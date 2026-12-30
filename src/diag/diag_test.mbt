// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "supervised diagnostics ROC/PR, confusion, calibration, survival" {
  let roc = @diag.plot_roc_pr([0.0, 0.2, 1.0], [0.0, 0.85, 1.0], auc=0.89)
  assert_true(roc.subtitle.contains("AUC"))
  assert_eq(roc.series.length(), 2)
  let cm = @diag.plot_confusion(
    [[8.0, 2.0], [1.0, 9.0]],
    labels=["neg", "pos"],
    normalize=true,
  )
  assert_eq(cm.series[0].kind, @spec.GeomKind::Heatmap)
  assert_eq(cm.series[0].labels.length(), 4)
  assert_true(cm.series[0].labels[0].contains("80%"))
  let cal = @diag.plot_calibration([0.1, 0.5, 0.9], [0.12, 0.48, 0.88])
  assert_eq(cal.series.length(), 3)
  let surv = @diag.plot_survival(
    [0.0, 2.0, 5.0, 8.0],
    [1.0, 0.8, 0.5, 0.2],
    lower_ci=[1.0, 0.65, 0.35, 0.1],
    upper_ci=[1.0, 0.95, 0.65, 0.35],
    censored_times=[3.0, 6.0],
  )
  assert_eq(surv.series.length(), 3)
}

///|
test "waterfall cumulative endpoint equals base plus sum of deltas" {
  let base = 0.5
  let items = [
    @diag.WaterfallItem::new("age", 0.25),
    @diag.WaterfallItem::new("income", -0.15),
    @diag.WaterfallItem::new("score", 0.4),
  ]
  let wf = @diag.plot_waterfall(base, items)
  let cum = wf.series[0]
  assert_eq(cum.name, "cumulative")
  let final_y = cum.ys[cum.ys.length() - 1]
  assert_true((final_y - (base + 0.25 - 0.15 + 0.4)).abs() < 1.0e-12)
  let imp = @diag.plot_feature_importance(["b", "a", "c"], [0.2, 0.9, 0.5], errors=[
    0.05, 0.1, 0.03,
  ])
  assert_eq(imp.series[0].labels, ["a", "c", "b"])
  let bee = @diag.plot_beeswarm(["f1"], [[-0.5, 0.1, 0.6, 0.9]], feature_values=[
    [1.0, 2.0, 5.0, 8.0],
  ])
  assert_true(bee.series.length() >= 2)
  let pdp = @diag.plot_pdp([0.0, 1.0, 2.0], [0.2, 0.5, 0.7])
  assert_eq(pdp.series.length(), 2)
}

///|
test "parallel coords, pareto frontier, and 1000-span waterfall invariants" {
  let pc = @diag.plot_parallel_coords(
    ["lr", "wd", "acc"],
    [[0.001, 0.01, 0.91], [0.01, 0.001, 0.85], [0.003, 0.005, 0.94]],
    highlight_index=2,
  )
  assert_eq(pc.series.length(), 3)
  let pareto = @diag.plot_pareto([1.0, 2.0, 3.0, 2.5], [4.0, 2.0, 1.0, 3.0])
  let frontier = pareto.series[1]
  assert_eq(frontier.name, "pareto_frontier")
  assert_eq(frontier.xs, [1.0, 2.0, 3.0])
  assert_eq(frontier.ys, [4.0, 2.0, 1.0])
  let train = @diag.plot_training_curves(
    [1.0, 2.0, 3.0],
    [("loss", [1.0, 0.3, 0.1])],
    log_y=true,
  )
  assert_eq(train.y_scale, @spec.Scale::Log10)
  let spans : Array[@diag.SpanRecord] = Array::makei(1000, fn(i) {
    @diag.SpanRecord::new(
      "span_\{i}",
      1000.0 + i.to_double() * 0.5,
      1.0 + (i % 10).to_double() * 0.25,
      depth=i % 5,
    )
  })
  let sw = @diag.plot_span_waterfall(spans)
  let segs = sw.series[0]
  assert_eq(segs.kind, @spec.GeomKind::Segment)
  assert_eq(segs.xs.length(), 2000)
  // First span shifted to relative t=0.
  assert_eq(segs.xs[0], 0.0)
  // Strict unique vertical lanes (no overlapping y coordinates).
  let seen_y : Map[Int32, Bool] = Map([])
  for i in 0..<1000 {
    let y0 = segs.ys[i * 2]
    let y1 = segs.ys[i * 2 + 1]
    assert_eq(y0, y1)
    let lane = y0.round().to_int()
    assert_false(seen_y.contains(lane))
    seen_y.set(lane, true)
  }
}

///|
test "parcoords_pick_meta preserves raw and normalized coordinates" {
  let dims = ["lr", "layers", "loss"]
  let rows = [[0.01, 2.0, 0.8], [0.1, 6.0, 0.2]]
  let meta = @diag.parcoords_pick_meta(dims, rows)
  assert_eq(meta.length(), 2)
  assert_eq(meta[0].row_index, 0)
  assert_true((meta[0].norm_values[0] - 0.0).abs() < 1.0e-12)
  assert_true((meta[1].norm_values[0] - 1.0).abs() < 1.0e-12)
  assert_true((meta[0].norm_values[2] - 1.0).abs() < 1.0e-12)
  assert_true((meta[1].norm_values[2] - 0.0).abs() < 1.0e-12)
}
