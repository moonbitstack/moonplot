// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Add a 2D heatmap encoded as `(col, row)` coordinates with numeric cell values in `labels`.
pub fn Plot::geom_heatmap(
  self : Plot,
  matrix : Array[Array[Double]],
  x_labels~ : Array[String] = [],
  y_labels~ : Array[String] = [],
  name~ : String = "heatmap",
) -> Plot {
  let xs : Array[Double] = []
  let ys : Array[Double] = []
  let labels : Array[String] = []
  for r in 0..<matrix.length() {
    let row = matrix[r]
    for c in 0..<row.length() {
      xs.push(c.to_double())
      ys.push(r.to_double())
      let x_tag = if c < x_labels.length() { x_labels[c] } else { "" }
      let y_tag = if r < y_labels.length() { y_labels[r] } else { "" }
      if !x_tag.is_empty() || !y_tag.is_empty() {
        labels.push("\{row[c]}|\{x_tag} / \{y_tag}")
      } else {
        labels.push("\{row[c]}")
      }
    }
  }
  if !x_labels.is_empty() {
    self.x_sc = @spec.Scale::Band(x_labels)
  }
  if !y_labels.is_empty() {
    self.y_sc = @spec.Scale::Band(y_labels)
  }
  self.add_series(name, @spec.GeomKind::Heatmap, xs, ys, labels, None, 1.0, 0.0)
}

///|
/// Add a 2D heatmap directly from a 2-D `@moonvec.NDArray`.
pub fn Plot::geom_heatmap_ndarray(
  self : Plot,
  grid : @moonvec.NDArray,
  x_labels~ : Array[String] = [],
  y_labels~ : Array[String] = [],
  name~ : String = "heatmap",
) -> Plot raise @moonvec.Refused {
  if grid.ndim() != 2 {
    raise @moonvec.Refused::Domain(
      message="Plot::geom_heatmap_ndarray expects 2-D array",
    )
  }
  let shape = grid.shape()
  let rows = shape[0]
  let cols = shape[1]
  let flat = grid.to_doubles()
  let matrix : Array[Array[Double]] = Array(capacity=rows)
  for r in 0..<rows {
    let row : Array[Double] = Array(capacity=cols)
    for c in 0..<cols {
      row.push(flat[r * cols + c])
    }
    matrix.push(row)
  }
  self.geom_heatmap(matrix, x_labels~, y_labels~, name~)
}

///|
fn vec_dist(a : Array[Double], b : Array[Double]) -> Double {
  let n = if a.length() < b.length() { a.length() } else { b.length() }
  let mut sum = 0.0
  for i in 0..<n {
    let d = a[i] - b[i]
    sum = sum + d * d
  }
  sum.sqrt()
}

///|
/// Result of agglomerative hierarchical clustering giving leaf ordering and dendrogram links.
#derive(Debug)
pub(all) struct ClusterOrder {
  /// Reordered leaf indices corresponding to the dendrogram leaves.
  leaves : Array[Int32]
  /// Merge tree edges as `(x0, y0, x1, y1)` segments in leaf-index / distance space.
  segments : Array[(Double, Double, Double, Double)]
}

///|
/// Compute agglomerative average-linkage hierarchical clustering over `vectors`.
pub fn cluster_order(vectors : Array[Array[Double]]) -> ClusterOrder {
  let n = vectors.length()
  if n <= 1 {
    return { leaves: if n == 1 { [0] } else { [] }, segments: [], }
  }
  let members : Array[Array[Int32]] = Array::makei(n, fn(i) { [i] })
  let active : Array[Bool] = Array::make(n, true)
  let heights : Array[Double] = Array::make(n, 0.0)
  let merges : Array[(Int32, Int32, Double)] = []
  let mut count = n
  while count > 1 {
    let mut best_i = -1
    let mut best_j = -1
    let mut best_d = 1.0e300
    for i in 0..<members.length() {
      if !active[i] {
        continue
      }
      for j = i + 1; j < members.length(); j = j + 1 {
        if !active[j] {
          continue
        }
        let mut sum = 0.0
        let mut pairs = 0
        for a in members[i] {
          for b in members[j] {
            sum = sum + vec_dist(vectors[a], vectors[b])
            pairs = pairs + 1
          }
        }
        let avg = if pairs > 0 { sum / pairs.to_double() } else { 0.0 }
        if avg < best_d {
          best_d = avg
          best_i = i
          best_j = j
        }
      }
    }
    if best_i < 0 || best_j < 0 {
      break
    }
    let merged : Array[Int32] = []
    for a in members[best_i] {
      merged.push(a)
    }
    for b in members[best_j] {
      merged.push(b)
    }
    active[best_i] = false
    active[best_j] = false
    merges.push((best_i, best_j, best_d))
    members.push(merged)
    active.push(true)
    heights.push(best_d)
    count = count - 1
  }
  let root = members.length() - 1
  let leaves = members[root]
  let pos : Map[Int32, Double] = Map([])
  for i in 0..<leaves.length() {
    pos.set(leaves[i], i.to_double())
  }
  for k in 0..<merges.length() {
    let (li, ri, _) = merges[k]
    let p_l = pos.get(li).unwrap_or(0.0)
    let p_r = pos.get(ri).unwrap_or(0.0)
    pos.set(n + k, (p_l + p_r) * 0.5)
  }
  let segs : Array[(Double, Double, Double, Double)] = []
  for k in 0..<merges.length() {
    let (li, ri, h) = merges[k]
    let p_l = pos.get(li).unwrap_or(0.0)
    let p_r = pos.get(ri).unwrap_or(0.0)
    let h_l = heights[li]
    let h_r = heights[ri]
    segs.push((p_l, h_l, p_l, h))
    segs.push((p_r, h_r, p_r, h))
    segs.push((p_l, h, p_r, h))
  }
  { leaves, segments: segs, }
}

///|
/// Add a clustered heatmap whose rows and columns are reordered by hierarchical clustering.
pub fn Plot::geom_clustermap(
  self : Plot,
  matrix : Array[Array[Double]],
  x_labels~ : Array[String] = [],
  y_labels~ : Array[String] = [],
  name~ : String = "clustermap",
) -> Plot {
  let rows = matrix.length()
  if rows == 0 {
    return self
  }
  let cols = matrix[0].length()
  let row_ord = cluster_order(matrix)
  let col_vecs : Array[Array[Double]] = Array::makei(cols, fn(c) {
    Array::makei(rows, fn(r) {
      if c < matrix[r].length() {
        matrix[r][c]
      } else {
        0.0
      }
    })
  })
  let col_ord = cluster_order(col_vecs)
  let reordered : Array[Array[Double]] = []
  let re_y : Array[String] = []
  let re_x : Array[String] = []
  for ri in row_ord.leaves {
    let src_row = matrix[ri]
    let dst_row : Array[Double] = Array(capacity=col_ord.leaves.length())
    for ci in col_ord.leaves {
      dst_row.push(if ci < src_row.length() { src_row[ci] } else { 0.0 })
    }
    reordered.push(dst_row)
    if ri < y_labels.length() {
      re_y.push(y_labels[ri])
    }
  }
  for ci in col_ord.leaves {
    if ci < x_labels.length() {
      re_x.push(x_labels[ci])
    }
  }
  ignore(self.geom_heatmap(reordered, x_labels=re_x, y_labels=re_y, name~))
  // Attach dendrogram segments along top edge for direct visual/SVG inspection.
  let max_h = col_ord.segments.fold(init=1.0, fn(acc, s) {
    let h = if s.1 > s.3 { s.1 } else { s.3 }
    if h > acc {
      h
    } else {
      acc
    }
  })
  let d_x0 : Array[Double] = []
  let d_y0 : Array[Double] = []
  let d_x1 : Array[Double] = []
  let d_y1 : Array[Double] = []
  for seg in col_ord.segments {
    d_x0.push(seg.0)
    d_y0.push(rows.to_double() - 0.35 + seg.1 / max_h * 0.65)
    d_x1.push(seg.2)
    d_y1.push(rows.to_double() - 0.35 + seg.3 / max_h * 0.65)
  }
  if !d_x0.is_empty() {
    ignore(
      self.geom_segment(
        d_x0,
        d_y0,
        d_x1,
        d_y1,
        name="\{name} dendrogram",
        color=self.th.axis,
        width=1.1,
      ),
    )
  }
  self
}

///|
fn interp_edge(
  p0 : Double,
  p1 : Double,
  v0 : Double,
  v1 : Double,
  level : Double,
) -> Double {
  let dv = v1 - v0
  if dv.abs() < 1.0e-15 {
    return (p0 + p1) * 0.5
  }
  let t = (level - v0) / dv
  let clamped = if t < 0.0 { 0.0 } else if t > 1.0 { 1.0 } else { t }
  p0 + clamped * (p1 - p0)
}

///|
/// Extract 2D iso-contour line segments `(x0, y0, x1, y1)` using 16-case Marching Squares.
pub fn marching_squares(
  grid : Array[Array[Double]],
  xs : Array[Double],
  ys : Array[Double],
  level : Double,
) -> Array[(Double, Double, Double, Double)] {
  let segs : Array[(Double, Double, Double, Double)] = []
  let rows = grid.length()
  if rows < 2 || ys.length() < rows {
    return segs
  }
  for r in 0..<(rows - 1) {
    let row0 = grid[r]
    let row1 = grid[r + 1]
    let cols = if row0.length() < row1.length() {
      row0.length()
    } else {
      row1.length()
    }
    if cols < 2 || xs.length() < cols {
      continue
    }
    let y0 = ys[r]
    let y1 = ys[r + 1]
    for c in 0..<(cols - 1) {
      let x0 = xs[c]
      let x1 = xs[c + 1]
      let v00 = row0[c]
      let v10 = row0[c + 1]
      let v11 = row1[c + 1]
      let v01 = row1[c]
      let mut mask = 0
      if v00 >= level {
        mask = mask | 1
      }
      if v10 >= level {
        mask = mask | 2
      }
      if v11 >= level {
        mask = mask | 4
      }
      if v01 >= level {
        mask = mask | 8
      }
      if mask == 0 || mask == 15 {
        continue
      }
      let e_b = (interp_edge(x0, x1, v00, v10, level), y0)
      let e_r = (x1, interp_edge(y0, y1, v10, v11, level))
      let e_t = (interp_edge(x0, x1, v01, v11, level), y1)
      let e_l = (x0, interp_edge(y0, y1, v00, v01, level))
      let center = (v00 + v10 + v11 + v01) * 0.25
      let push = fn(a : (Double, Double), b : (Double, Double)) {
        segs.push((a.0, a.1, b.0, b.1))
      }
      match mask {
        1 | 14 => push(e_l, e_b)
        2 | 13 => push(e_b, e_r)
        3 | 12 => push(e_l, e_r)
        4 | 11 => push(e_r, e_t)
        5 =>
          if center >= level {
            push(e_l, e_t)
            push(e_b, e_r)
          } else {
            push(e_l, e_b)
            push(e_r, e_t)
          }
        6 | 9 => push(e_b, e_t)
        7 | 8 => push(e_l, e_t)
        10 =>
          if center >= level {
            push(e_l, e_b)
            push(e_r, e_t)
          } else {
            push(e_l, e_t)
            push(e_b, e_r)
          }
        _ => ()
      }
    }
  }
  segs
}

///|
/// Add iso-contour line layers extracted via Marching Squares for each level.
pub fn Plot::geom_contour(
  self : Plot,
  grid : Array[Array[Double]],
  xs : Array[Double],
  ys : Array[Double],
  levels : Array[Double],
  name~ : String = "contour",
  palette~ : @spec.ColorPalette = @spec.ColorPalette::Viridis,
) -> Plot {
  let colors = palette.colors(levels.length())
  for i in 0..<levels.length() {
    let lvl = levels[i]
    let segs = marching_squares(grid, xs, ys, lvl)
    let pxs : Array[Double] = Array(capacity=segs.length() * 2)
    let pys : Array[Double] = Array(capacity=segs.length() * 2)
    for seg in segs {
      pxs.push(seg.0)
      pys.push(seg.1)
      pxs.push(seg.2)
      pys.push(seg.3)
    }
    ignore(
      self.add_series(
        "\{name} \{lvl}",
        @spec.GeomKind::Contour,
        pxs,
        pys,
        ["\{lvl}"],
        Some(colors[i]),
        1.5,
        0.0,
      ),
    )
  }
  self
}
