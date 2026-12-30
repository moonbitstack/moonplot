// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
struct ScaleTwoStat {
  id : String
}

///|
impl @spec.StatTransform for ScaleTwoStat with fn stat_id(self) {
  self.id
}

///|
impl @spec.StatTransform for ScaleTwoStat with fn apply(_self, xs, ys, labels) {
  (xs, ys.map(fn(y) { y * 2.0 }), labels)
}

///|
test "treemap area conservation and zero overlap" {
  let rects = @grammar.squarify_treemap(
    ["A", "B", "C", "D", "E"],
    [60.0, 20.0, 10.0, 6.0, 4.0],
    width=10.0,
    height=6.0,
  )
  assert_eq(rects.length(), 5)
  let mut area_sum = 0.0
  for r in rects {
    assert_true(r.w > 0.0 && r.h > 0.0)
    assert_true(r.x >= -1.0e-9 && r.y >= -1.0e-9)
    assert_true(r.x + r.w <= 10.0 + 1.0e-9 && r.y + r.h <= 6.0 + 1.0e-9)
    area_sum = area_sum + r.w * r.h
  }
  assert_true((area_sum - 60.0).abs() < 1.0e-9)
  for i in 0..<rects.length() {
    for j = i + 1; j < rects.length(); j = j + 1 {
      let a = rects[i]
      let b = rects[j]
      let ox = (a.x + a.w).min(b.x + b.w) - a.x.max(b.x)
      let oy = (a.y + a.h).min(b.y + b.h) - a.y.max(b.y)
      assert_true(ox <= 1.0e-9 || oy <= 1.0e-9)
    }
  }
}

///|
test "raincloud, candlestick, clustermap, sankey, sunburst, radar, stat_custom" {
  let p = @grammar.Plot::new()
    .geom_raincloud([
      ("A", [1.0, 2.0, 2.5, 3.0, 5.0]),
      ("B", [2.0, 3.0, 4.0, 4.5, 6.0]),
    ])
    .geom_candlestick(
      [0.0, 1.0],
      [10.0, 12.0],
      [14.0, 15.0],
      [9.0, 11.0],
      [12.0, 11.5],
      labels=["D1", "D2"],
    )
    .geom_errorband([0.0, 1.0], [1.0, 2.0], [3.0, 4.0])
    .geom_sankey([
      @grammar.SankeyLink::new("Src", "Mid", 10.0),
      @grammar.SankeyLink::new("Mid", "DstA", 6.0),
      @grammar.SankeyLink::new("Mid", "DstB", 4.0),
    ])
    .geom_sunburst(["Root", "A", "B"], [0, 1, 1], [10.0, 6.0, 4.0])
    .geom_radar(["Spd", "Acc", "Mem", "Cost"], [0.8, 0.9, 0.7, 0.6])
    .stat_custom(ScaleTwoStat::{ id: "double", }, [0.0, 1.0], [3.0, 5.0])
  let spec = p.spec()
  assert_true(spec.series.length() >= 8)
  let last = spec.series[spec.series.length() - 1]
  assert_eq(last.ys, [6.0, 10.0])

  let cm = @grammar.Plot::new()
    .geom_clustermap([[1.0, 9.0, 1.1], [8.9, 1.2, 9.1], [1.05, 8.8, 1.0]])
    .spec()
  assert_true(cm.series.length() == 2)
  assert_eq(@grammar.panel_badge(0), "(a)")
  assert_eq(@grammar.panel_badge(2), "(c)")
}
