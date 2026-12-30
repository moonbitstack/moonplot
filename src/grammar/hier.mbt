// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A single directed weighted edge in a Sankey flow diagram.
#derive(Debug)
pub(all) struct SankeyLink {
  /// Source node name.
  source : String
  /// Target node name.
  target : String
  /// Positive flow magnitude.
  value : Double
}

///|
/// Construct a `SankeyLink`.
pub fn SankeyLink::new(
  source : String,
  target : String,
  value : Double,
) -> SankeyLink {
  { source, target, value, }
}

///|
/// A laid-out rectangle produced by `squarify_treemap`.
#derive(Debug)
pub(all) struct TreemapRect {
  /// Node label.
  label : String
  /// Positive node weight.
  value : Double
  /// Left coordinate in normalised `[0, width]` space.
  x : Double
  /// Top coordinate in normalised `[0, height]` space.
  y : Double
  /// Rectangle width.
  w : Double
  /// Rectangle height.
  h : Double
}

///|
fn worst_ratio(row : Array[Double], side : Double) -> Double {
  if row.is_empty() || side <= 0.0 {
    return 1.0e300
  }
  let mut sum = 0.0
  let mut mn = row[0]
  let mut mx = row[0]
  for v in row {
    sum = sum + v
    if v < mn {
      mn = v
    }
    if v > mx {
      mx = v
    }
  }
  if mn <= 0.0 || sum <= 0.0 {
    return 1.0e300
  }
  let s2 = side * side
  let r1 = s2 * mx / (sum * sum)
  let r2 = sum * sum / (s2 * mn)
  if r1 > r2 {
    r1
  } else {
    r2
  }
}

///|
/// Lay out weighted items into non-overlapping rectangles using the Bruls-Huizing-van Wijk
/// Squarified Treemap algorithm with exact total area conservation.
pub fn squarify_treemap(
  labels : Array[String],
  values : Array[Double],
  width~ : Double = 1.0,
  height~ : Double = 1.0,
) -> Array[TreemapRect] {
  let n = if labels.length() < values.length() {
    labels.length()
  } else {
    values.length()
  }
  let items : Array[(String, Double)] = []
  let mut total = 0.0
  for i in 0..<n {
    if values[i] > 0.0 {
      items.push((labels[i], values[i]))
      total = total + values[i]
    }
  }
  if items.is_empty() || total <= 0.0 || width <= 0.0 || height <= 0.0 {
    return []
  }
  items.sort_by(fn(a, b) {
    if b.1 > a.1 {
      1
    } else if b.1 < a.1 {
      -1
    } else {
      0
    }
  })
  let total_area = width * height
  let areas : Array[Double] = Array::makei(items.length(), fn(i) {
    items[i].1 / total * total_area
  })
  let out : Array[TreemapRect] = Array(capacity=items.length())
  let mut x = 0.0
  let mut y = 0.0
  let mut w = width
  let mut h = height
  let mut idx = 0
  while idx < items.length() {
    let horiz = w >= h
    let side = if horiz { h } else { w }
    let row_vals : Array[Double] = [areas[idx]]
    let mut best_end = idx + 1
    while best_end < items.length() {
      let cur_worst = worst_ratio(row_vals, side)
      row_vals.push(areas[best_end])
      let next_worst = worst_ratio(row_vals, side)
      if next_worst <= cur_worst {
        best_end = best_end + 1
      } else {
        ignore(row_vals.pop())
        break
      }
    }
    let mut row_sum = 0.0
    for k in idx..<best_end {
      row_sum = row_sum + areas[k]
    }
    let strip = if side > 0.0 { row_sum / side } else { 0.0 }
    let mut cursor = 0.0
    for k in idx..<best_end {
      let span = if strip > 0.0 { areas[k] / strip } else { 0.0 }
      if horiz {
        out.push({
          label: items[k].0,
          value: items[k].1,
          x,
          y: y + cursor,
          w: strip,
          h: span,
        })
      } else {
        out.push({
          label: items[k].0,
          value: items[k].1,
          x: x + cursor,
          y,
          w: span,
          h: strip,
        })
      }
      cursor = cursor + span
    }
    if horiz {
      x = x + strip
      w = w - strip
    } else {
      y = y + strip
      h = h - strip
    }
    idx = best_end
  }
  out
}

///|
/// Add a Squarified Treemap hierarchy layer encoding `(x, y)` / `(x + w, y + h)` box pairs.
pub fn Plot::geom_treemap(
  self : Plot,
  labels : Array[String],
  values : Array[Double],
  name~ : String = "treemap",
  color? : @moonrgba.Color,
) -> Plot {
  let rects = squarify_treemap(labels, values, width=1.0, height=1.0)
  let xs : Array[Double] = Array(capacity=rects.length() * 2)
  let ys : Array[Double] = Array(capacity=rects.length() * 2)
  let rlabels : Array[String] = Array(capacity=rects.length())
  for r in rects {
    xs.push(r.x)
    ys.push(r.y)
    xs.push(r.x + r.w)
    ys.push(r.y + r.h)
    rlabels.push("\{r.label}|\{r.value}")
  }
  self.add_series(
    name,
    @spec.GeomKind::Treemap,
    xs,
    ys,
    rlabels,
    color,
    1.0,
    0.0,
  )
}

///|
/// Add a layered Sankey flow diagram computed by DAG depth assignment and flow balancing.
pub fn Plot::geom_sankey(
  self : Plot,
  links : Array[SankeyLink],
  name~ : String = "sankey",
  color? : @moonrgba.Color,
) -> Plot {
  if links.is_empty() {
    return self
  }
  let nodes : Array[String] = []
  let node_idx : Map[String, Int32] = Map([])
  let ensure = fn(lbl : String) -> Int32 {
    match node_idx.get(lbl) {
      Some(i) => i
      None => {
        let i = nodes.length()
        node_idx.set(lbl, i)
        nodes.push(lbl)
        i
      }
    }
  }
  let clean : Array[(Int32, Int32, Double)] = []
  for l in links {
    if l.value > 0.0 {
      clean.push((ensure(l.source), ensure(l.target), l.value))
    }
  }
  let n = nodes.length()
  let layer : Array[Int32] = Array::make(n, 0)
  let in_flow : Array[Double] = Array::make(n, 0.0)
  let out_flow : Array[Double] = Array::make(n, 0.0)
  for e in clean {
    out_flow[e.0] = out_flow[e.0] + e.2
    in_flow[e.1] = in_flow[e.1] + e.2
  }
  // Relax longest-path layer assignment (bounded by n iterations for cycle safety).
  for _ in 0..<n {
    let mut changed = false
    for e in clean {
      if layer[e.1] < layer[e.0] + 1 {
        layer[e.1] = layer[e.0] + 1
        changed = true
      }
    }
    if !changed {
      break
    }
  }
  let mut max_layer = 0
  for l in layer {
    if l > max_layer {
      max_layer = l
    }
  }
  let buckets : Array[Array[Int32]] = Array::makei(max_layer + 1, fn(_) { [] })
  for i in 0..<n {
    buckets[layer[i]].push(i)
  }
  let node_y : Array[Double] = Array::make(n, 0.5)
  let node_h : Array[Double] = Array::make(n, 0.1)
  let mut max_col_flow = 1.0
  for b in buckets {
    let mut s = 0.0
    for i in b {
      let f = if out_flow[i] > in_flow[i] { out_flow[i] } else { in_flow[i] }
      s = s + f
    }
    if s > max_col_flow {
      max_col_flow = s
    }
  }
  for b in buckets {
    let mut cur = 0.05
    for i in b {
      let f = if out_flow[i] > in_flow[i] { out_flow[i] } else { in_flow[i] }
      let h = f / max_col_flow * 0.8
      node_y[i] = cur + h * 0.5
      node_h[i] = if h < 0.03 { 0.03 } else { h }
      cur = cur + h + 0.04
    }
  }
  let xs : Array[Double] = []
  let ys : Array[Double] = []
  let labels : Array[String] = []
  let x_denom = if max_layer > 0 { max_layer.to_double() } else { 1.0 }
  for e in clean {
    let x0 = layer[e.0].to_double() / x_denom
    let x1 = layer[e.1].to_double() / x_denom
    xs.push(x0)
    ys.push(node_y[e.0])
    xs.push(x1)
    ys.push(node_y[e.1])
    labels.push("\{nodes[e.0]}->\{nodes[e.1]}|\{e.2}")
  }
  self.add_series(name, @spec.GeomKind::Sankey, xs, ys, labels, color, 2.0, 0.0)
}

///|
/// Add a radial multi-ring Sunburst hierarchy chart encoding `(start_angle, end_angle)` and `(ring_depth, value)`.
pub fn Plot::geom_sunburst(
  self : Plot,
  labels : Array[String],
  depths : Array[Int32],
  values : Array[Double],
  name~ : String = "sunburst",
  color? : @moonrgba.Color,
) -> Plot {
  let n = [labels.length(), depths.length(), values.length()].fold(
    init=labels.length(),
    fn(acc, v) { if v < acc { v } else { acc } },
  )
  let xs : Array[Double] = []
  let ys : Array[Double] = []
  let out_labels : Array[String] = []
  let mut max_d = 0
  for i in 0..<n {
    if depths[i] > max_d {
      max_d = depths[i]
    }
  }
  for d in 0..<=max_d {
    let mut sum = 0.0
    for i in 0..<n {
      if depths[i] == d && values[i] > 0.0 {
        sum = sum + values[i]
      }
    }
    if sum <= 0.0 {
      continue
    }
    let mut angle = 0.0
    let two_pi = 2.0 * @math.PI
    for i in 0..<n {
      if depths[i] == d && values[i] > 0.0 {
        let span = values[i] / sum * two_pi
        xs.push(angle)
        ys.push(d.to_double())
        xs.push(angle + span)
        ys.push(values[i])
        out_labels.push("\{labels[i]}|\{values[i]}")
        angle = angle + span
      }
    }
  }
  self.add_series(
    name,
    @spec.GeomKind::Sunburst,
    xs,
    ys,
    out_labels,
    color,
    1.5,
    0.0,
  )
}
