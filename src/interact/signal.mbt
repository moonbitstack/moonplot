// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Polygon point-in-polygon test using bounding-box pruning + even-odd ray casting.
/// Accurately handles arbitrary concave (e.g. U-shaped) screen-space lasso paths.
pub fn point_in_polygon(
  px : Double,
  py : Double,
  poly : Array[(Double, Double)],
) -> Bool {
  let n = poly.length()
  if n < 3 {
    return false
  }
  let mut min_x = poly[0].0
  let mut max_x = poly[0].0
  let mut min_y = poly[0].1
  let mut max_y = poly[0].1
  for pt in poly {
    if pt.0 < min_x {
      min_x = pt.0
    }
    if pt.0 > max_x {
      max_x = pt.0
    }
    if pt.1 < min_y {
      min_y = pt.1
    }
    if pt.1 > max_y {
      max_y = pt.1
    }
  }
  if px < min_x || px > max_x || py < min_y || py > max_y {
    return false
  }
  let mut inside = false
  let mut j = n - 1
  for i in 0..<n {
    let xi = poly[i].0
    let yi = poly[i].1
    let xj = poly[j].0
    let yj = poly[j].1
    let straddles = (yi > py) != (yj > py)
    if straddles {
      let x_int = (xj - xi) * (py - yi) / (yj - yi) + xi
      if px < x_int {
        inside = !inside
      }
    }
    j = i
  }
  inside
}

///|
/// Freeform polygon lasso selection summary with matched `(series_idx, point_idx)` indices.
#derive(Debug)
pub(all) struct LassoSelection {
  /// Closed screen-space polygon vertices defining the lasso.
  polygon : Array[(Double, Double)]
  /// Matched `(series_idx, point_idx)` pairs inside the polygon.
  indices : Array[(Int32, Int32)]
}

///|
/// Select all `(series_idx, point_idx)` marks enclosed by a screen-space polygon lasso.
pub fn lasso_select(
  plot : @spec.PlotSpec,
  polygon : Array[(Double, Double)],
  width~ : Double = 640.0,
  height~ : Double = 400.0,
) -> LassoSelection {
  let layout = layout_of(plot, width~, height~)
  let indices : Array[(Int32, Int32)] = []
  if polygon.length() < 3 {
    return { polygon, indices, }
  }
  for si in 0..<plot.series.length() {
    let s = plot.series[si]
    let count = if s.xs.length() < s.ys.length() {
      s.xs.length()
    } else {
      s.ys.length()
    }
    for pi in 0..<count {
      let (sx, sy) = data_to_screen(layout, s.xs[pi], s.ys[pi])
      if point_in_polygon(sx, sy, polygon) {
        indices.push((si, pi))
      }
    }
  }
  { polygon, indices, }
}

///|
/// Multi-axis brush filter for parallel-coordinates plots.
/// Each entry `(axis_idx, y_min, y_max)` constrains the normalised `[0, 1]` value on that axis.
pub fn parcoords_select(
  rows : Array[Array[Double]],
  ranges : Array[(Int32, Double, Double)],
) -> Array[Int32] {
  let matched : Array[Int32] = []
  for ri in 0..<rows.length() {
    let row = rows[ri]
    let mut ok = true
    for r in ranges {
      let (axis, lo, hi) = r
      if axis < 0 || axis >= row.length() {
        ok = false
        break
      }
      let v = row[axis]
      if v < lo || v > hi {
        ok = false
        break
      }
    }
    if ok {
      matched.push(ri)
    }
  }
  matched
}

///|
/// Declarative sans-DOM cross-filtering selection signal ready for `@moondash` `DataTable`.
#derive(Debug)
pub(all) enum SelectionSignal {
  /// Single clicked or hovered datum.
  PointSelect(series_idx~ : Int32, point_idx~ : Int32, x~ : Double, y~ : Double)
  /// Rectangular interval brush selection.
  IntervalBrush(
    x_min~ : Double,
    x_max~ : Double,
    y_min~ : Double,
    y_max~ : Double,
    indices~ : Array[(Int32, Int32)],
  )
  /// Arbitrary freeform polygon lasso selection.
  PolygonLasso(indices~ : Array[(Int32, Int32)])
  /// Zoom/pan domain update.
  ZoomDomain(x0~ : Double, x1~ : Double, y0~ : Double, y1~ : Double)
  /// Parallel-coordinates multi-axis row filter.
  ParcoordsBrush(rows~ : Array[Int32])
}

///|
/// Extract the selected point indices from a `SelectionSignal` for cross-filtering.
pub fn SelectionSignal::row_indices(self : SelectionSignal) -> Array[Int32] {
  match self {
    PointSelect(point_idx~, ..) => [point_idx]
    IntervalBrush(indices~, ..) | PolygonLasso(indices~) => {
      let out : Array[Int32] = []
      let seen : Map[Int32, Bool] = Map([])
      for pair in indices {
        if !seen.contains(pair.1) {
          seen.set(pair.1, true)
          out.push(pair.1)
        }
      }
      out.sort()
      out
    }
    ParcoordsBrush(rows~) => rows.copy()
    ZoomDomain(..) => []
  }
}

///|
/// Serialise a `SelectionSignal` to JSON for zero-glue `@moondash` prop linking.
pub fn SelectionSignal::to_json(self : SelectionSignal) -> Json {
  let pair_arr = fn(xs : Array[(Int32, Int32)]) -> Json {
    let out : Array[Json] = Array(capacity=xs.length())
    for p in xs {
      out.push(
        Json::array([
          Json::number(p.0.to_double()),
          Json::number(p.1.to_double()),
        ]),
      )
    }
    Json::array(out)
  }
  match self {
    PointSelect(series_idx~, point_idx~, x~, y~) =>
      Json::object({
        "kind": Json::string("point"),
        "series_idx": Json::number(series_idx.to_double()),
        "point_idx": Json::number(point_idx.to_double()),
        "x": Json::number(x),
        "y": Json::number(y),
      })
    IntervalBrush(x_min~, x_max~, y_min~, y_max~, indices~) =>
      Json::object({
        "kind": Json::string("brush"),
        "x_min": Json::number(x_min),
        "x_max": Json::number(x_max),
        "y_min": Json::number(y_min),
        "y_max": Json::number(y_max),
        "indices": pair_arr(indices),
      })
    PolygonLasso(indices~) =>
      Json::object({
        "kind": Json::string("lasso"),
        "indices": pair_arr(indices),
      })
    ZoomDomain(x0~, x1~, y0~, y1~) =>
      Json::object({
        "kind": Json::string("zoom"),
        "x0": Json::number(x0),
        "x1": Json::number(x1),
        "y0": Json::number(y0),
        "y1": Json::number(y1),
      })
    ParcoordsBrush(rows~) => {
      let out : Array[Json] = Array(capacity=rows.length())
      for r in rows {
        out.push(Json::number(r.to_double()))
      }
      Json::object({
        "kind": Json::string("parcoords"),
        "rows": Json::array(out),
      })
    }
  }
}

///|
/// Convert a `SelectionSignal` into a dense boolean bitmap over `total_rows`.
pub fn SelectionSignal::to_bitmap(
  self : SelectionSignal,
  total_rows : Int32,
) -> Array[Bool] {
  let mask = Array::make(if total_rows < 0 { 0 } else { total_rows }, false)
  for idx in self.row_indices() {
    if idx >= 0 && idx < mask.length() {
      mask[idx] = true
    }
  }
  mask
}
