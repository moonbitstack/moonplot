// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Five-number summary with Tukey 1.5x IQR whisker bounds and outlier points.
#derive(Debug)
pub(all) struct FiveNum {
  min_val : Double
  q1 : Double
  median : Double
  q3 : Double
  max_val : Double
  whisker_lo : Double
  whisker_hi : Double
  outliers : Array[Double]
}

///|
/// Compute Type-7 linear-interpolation quantile matching NumPy and `moonstat.quantile`.
fn quantile_sorted(sorted : Array[Double], q : Double) -> Double {
  let n = sorted.length()
  if n == 0 {
    return 0.0
  }
  if n == 1 {
    return sorted[0]
  }
  let pos = q * (n - 1).to_double()
  let lo = pos.floor().to_int()
  let hi = if lo + 1 < n { lo + 1 } else { lo }
  let frac = pos - lo.to_double()
  sorted[lo] * (1.0 - frac) + sorted[hi] * frac
}

///|
/// Compute the Tukey five-number summary, whisker endpoints, and outliers.
pub fn five_number_summary(values : Array[Double]) -> FiveNum {
  if values.is_empty() {
    return {
      min_val: 0.0,
      q1: 0.0,
      median: 0.0,
      q3: 0.0,
      max_val: 0.0,
      whisker_lo: 0.0,
      whisker_hi: 0.0,
      outliers: [],
    }
  }
  let sorted = values.copy()
  sorted.sort()
  let min_val = sorted[0]
  let max_val = sorted[sorted.length() - 1]
  let q1 = quantile_sorted(sorted, 0.25)
  let median = quantile_sorted(sorted, 0.5)
  let q3 = quantile_sorted(sorted, 0.75)
  let iqr = q3 - q1
  let lo_fence = q1 - 1.5 * iqr
  let hi_fence = q3 + 1.5 * iqr
  let mut whisker_lo = max_val
  let mut whisker_hi = min_val
  let outliers : Array[Double] = []
  for v in sorted {
    if v < lo_fence || v > hi_fence {
      outliers.push(v)
    } else {
      if v < whisker_lo {
        whisker_lo = v
      }
      if v > whisker_hi {
        whisker_hi = v
      }
    }
  }
  if whisker_lo > whisker_hi {
    whisker_lo = min_val
    whisker_hi = max_val
  }
  { min_val, q1, median, q3, max_val, whisker_lo, whisker_hi, outliers, }
}

///|
/// Evaluate a Gaussian kernel density estimate using Silverman's bandwidth rule by default.
pub fn gaussian_kde(
  values : Array[Double],
  grid_points~ : Int32 = 64,
  bandwidth? : Double,
) -> (Array[Double], Array[Double]) {
  let n = values.length()
  if n == 0 {
    return ([], [])
  }
  let m = if grid_points < 2 { 2 } else { grid_points }
  let mut sum = 0.0
  let mut lo = values[0]
  let mut hi = values[0]
  for v in values {
    sum = sum + v
    if v < lo {
      lo = v
    }
    if v > hi {
      hi = v
    }
  }
  let mean = sum / n.to_double()
  let mut var_sum = 0.0
  for v in values {
    let d = v - mean
    var_sum = var_sum + d * d
  }
  let std = if n > 1 { (var_sum / (n - 1).to_double()).sqrt() } else { 1.0 }
  let bw = match bandwidth {
    Some(b) => if b > 1.0e-9 { b } else { 1.0 }
    None => {
      let s = if std > 1.0e-9 { std } else { 1.0 }
      1.06 * s * @math.pow(n.to_double(), -0.2)
    }
  }
  let g_lo = lo - 3.0 * bw
  let g_hi = hi + 3.0 * bw
  let span = if g_hi > g_lo { g_hi - g_lo } else { 1.0 }
  let norm = 1.0 / (n.to_double() * bw * (2.0 * @math.PI).sqrt())
  let xs : Array[Double] = Array(capacity=m)
  let ys : Array[Double] = Array(capacity=m)
  for i in 0..<m {
    let x = g_lo + span * i.to_double() / (m - 1).to_double()
    let mut acc = 0.0
    for v in values {
      let u = (x - v) / bw
      acc = acc + @math.exp(-0.5 * u * u)
    }
    xs.push(x)
    ys.push(acc * norm)
  }
  (xs, ys)
}

///|
/// Add a Tukey boxplot layer encoding 5-tuples `(w_lo, q1, median, q3, w_hi)` per group.
pub fn Plot::geom_boxplot(
  self : Plot,
  groups : Array[(String, Array[Double])],
  name~ : String = "boxplot",
  color? : @moonrgba.Color,
) -> Plot {
  let xs : Array[Double] = []
  let ys : Array[Double] = []
  let labels : Array[String] = []
  let out_xs : Array[Double] = []
  let out_ys : Array[Double] = []
  for i in 0..<groups.length() {
    let (lbl, vals) = groups[i]
    let f = five_number_summary(vals)
    let gx = i.to_double()
    labels.push(lbl)
    xs.push(gx)
    ys.push(f.whisker_lo)
    xs.push(gx)
    ys.push(f.q1)
    xs.push(gx)
    ys.push(f.median)
    xs.push(gx)
    ys.push(f.q3)
    xs.push(gx)
    ys.push(f.whisker_hi)
    for o in f.outliers {
      out_xs.push(gx)
      out_ys.push(o)
    }
  }
  ignore(
    self.add_series(
      name,
      @spec.GeomKind::BoxPlot,
      xs,
      ys,
      labels,
      color,
      1.5,
      0.0,
    ),
  )
  if !out_xs.is_empty() {
    ignore(
      self.add_series(
        "\{name} outliers",
        @spec.GeomKind::Scatter,
        out_xs,
        out_ys,
        [],
        color,
        1.0,
        3.0,
      ),
    )
  }
  self
}

///|
/// Add mirrored Gaussian KDE violin polygons for each named group.
pub fn Plot::geom_violin(
  self : Plot,
  groups : Array[(String, Array[Double])],
  width~ : Double = 0.35,
  grid_points~ : Int32 = 32,
  name~ : String = "violin",
  color? : @moonrgba.Color,
) -> Plot {
  for i in 0..<groups.length() {
    let (lbl, vals) = groups[i]
    let (y_grid, dens) = gaussian_kde(vals, grid_points~)
    if y_grid.is_empty() {
      continue
    }
    let mut peak = 0.0
    for d in dens {
      if d > peak {
        peak = d
      }
    }
    let scale = if peak > 0.0 { width / peak } else { 0.0 }
    let cx = i.to_double()
    let xs : Array[Double] = Array(capacity=y_grid.length() * 2)
    let ys : Array[Double] = Array(capacity=y_grid.length() * 2)
    for j in 0..<y_grid.length() {
      xs.push(cx + dens[j] * scale)
      ys.push(y_grid[j])
    }
    for j = y_grid.length() - 1; j >= 0; j = j - 1 {
      xs.push(cx - dens[j] * scale)
      ys.push(y_grid[j])
    }
    let g_name = if groups.length() == 1 { name } else { lbl }
    ignore(
      self.add_series(
        g_name,
        @spec.GeomKind::Violin,
        xs,
        ys,
        [lbl],
        color,
        1.5,
        0.0,
      ),
    )
  }
  self
}

///|
/// Add a filled Gaussian kernel density curve layer.
pub fn Plot::geom_density(
  self : Plot,
  values : Array[Double],
  grid_points~ : Int32 = 64,
  bandwidth? : Double,
  name~ : String = "density",
  color? : @moonrgba.Color,
) -> Plot {
  let (xs, ys) = gaussian_kde(values, grid_points~, bandwidth?)
  self.geom_area(xs, ys, name~, color?)
}

///|
/// Add an empirical cumulative distribution step curve.
pub fn Plot::geom_ecdf(
  self : Plot,
  values : Array[Double],
  name~ : String = "ecdf",
  color? : @moonrgba.Color,
) -> Plot {
  if values.is_empty() {
    return self
  }
  let sorted = values.copy()
  sorted.sort()
  let n = sorted.length()
  let xs : Array[Double] = Array(capacity=n * 2)
  let ys : Array[Double] = Array(capacity=n * 2)
  for i in 0..<n {
    let prev_y = i.to_double() / n.to_double()
    let next_y = (i + 1).to_double() / n.to_double()
    xs.push(sorted[i])
    ys.push(prev_y)
    xs.push(sorted[i])
    ys.push(next_y)
  }
  self.geom_line(xs, ys, name~, color?)
}

///|
/// Add a filled band polygon between `ymin` and `ymax`.
pub fn Plot::geom_ribbon(
  self : Plot,
  xs : Array[Double],
  ymin : Array[Double],
  ymax : Array[Double],
  name~ : String = "ribbon",
  color? : @moonrgba.Color,
) -> Plot {
  let n = [xs.length(), ymin.length(), ymax.length()].fold(init=xs.length(), fn(
    acc,
    v,
  ) {
    if v < acc {
      v
    } else {
      acc
    }
  })
  if n == 0 {
    return self
  }
  let pxs : Array[Double] = Array(capacity=n * 2)
  let pys : Array[Double] = Array(capacity=n * 2)
  for i in 0..<n {
    pxs.push(xs[i])
    pys.push(ymax[i])
  }
  for i = n - 1; i >= 0; i = i - 1 {
    pxs.push(xs[i])
    pys.push(ymin[i])
  }
  self.add_series(name, @spec.GeomKind::Ribbon, pxs, pys, [], color, 1.0, 0.0)
}

///|
/// Add vertical error bars encoded as `(x, y - lo), (x, y), (x, y + hi)` triples.
pub fn Plot::geom_errorbar(
  self : Plot,
  xs : Array[Double],
  ys : Array[Double],
  yerr_lo : Array[Double],
  yerr_hi : Array[Double],
  name~ : String = "errorbar",
  color? : @moonrgba.Color,
) -> Plot {
  let n = [xs.length(), ys.length(), yerr_lo.length(), yerr_hi.length()].fold(
    init=xs.length(),
    fn(acc, v) { if v < acc { v } else { acc } },
  )
  let exs : Array[Double] = Array(capacity=n * 3)
  let eys : Array[Double] = Array(capacity=n * 3)
  for i in 0..<n {
    exs.push(xs[i])
    eys.push(ys[i] - yerr_lo[i])
    exs.push(xs[i])
    eys.push(ys[i])
    exs.push(xs[i])
    eys.push(ys[i] + yerr_hi[i])
  }
  self.add_series(name, @spec.GeomKind::ErrorBar, exs, eys, [], color, 1.5, 3.0)
}

///|
/// Smoothing regression method for `geom_smooth`.
#derive(Debug)
pub(all) enum SmoothMethod {
  Ols
  Loess(Double)
}

///|
fn tricube(u : Double) -> Double {
  let a = u.abs()
  if a >= 1.0 {
    0.0
  } else {
    let t = 1.0 - a * a * a
    t * t * t
  }
}

///|
fn loess_eval(
  xs : Array[Double],
  ys : Array[Double],
  x0 : Double,
  span : Double,
) -> (Double, Double) {
  let n = xs.length()
  let clamped = if span < 0.15 { 0.15 } else if span > 1.0 { 1.0 } else { span }
  let k = (clamped * n.to_double()).ceil().to_int()
  let kk = if k < 2 { 2 } else if k > n { n } else { k }
  let dists : Array[Double] = Array::makei(n, fn(i) { (xs[i] - x0).abs() })
  dists.sort()
  let h = if dists[kk - 1] > 1.0e-12 { dists[kk - 1] } else { 1.0 }
  let mut sw = 0.0
  let mut sx = 0.0
  let mut sy = 0.0
  let mut sxx = 0.0
  let mut sxy = 0.0
  for i in 0..<n {
    let w = tricube((xs[i] - x0) / h)
    if w > 0.0 {
      let dx = xs[i] - x0
      sw = sw + w
      sx = sx + w * dx
      sy = sy + w * ys[i]
      sxx = sxx + w * dx * dx
      sxy = sxy + w * dx * ys[i]
    }
  }
  let denom = sw * sxx - sx * sx
  let y_hat = if denom.abs() > 1.0e-12 {
    (sxx * sy - sx * sxy) / denom
  } else if sw > 0.0 {
    sy / sw
  } else {
    0.0
  }
  let mut wss = 0.0
  for i in 0..<n {
    let w = tricube((xs[i] - x0) / h)
    let r = ys[i] - y_hat
    wss = wss + w * r * r
  }
  let se = if sw > 1.0e-12 { (wss / (sw * sw)).sqrt() } else { 0.0 }
  (y_hat, se)
}

///|
/// Add an OLS linear or LOESS local regression smooth curve with optional 95% confidence ribbon.
pub fn Plot::geom_smooth(
  self : Plot,
  xs : Array[Double],
  ys : Array[Double],
  mode~ : SmoothMethod = SmoothMethod::Ols,
  steps~ : Int32 = 40,
  se~ : Bool = true,
  name~ : String = "smooth",
  color? : @moonrgba.Color,
) -> Plot {
  let n = if xs.length() < ys.length() { xs.length() } else { ys.length() }
  if n < 2 {
    return self
  }
  let m = if steps < 2 { 2 } else { steps }
  let mut lo = xs[0]
  let mut hi = xs[0]
  for i in 0..<n {
    if xs[i] < lo {
      lo = xs[i]
    }
    if xs[i] > hi {
      hi = xs[i]
    }
  }
  let span = if hi > lo { hi - lo } else { 1.0 }
  let fxs : Array[Double] = Array(capacity=m)
  let fys : Array[Double] = Array(capacity=m)
  let y_lo : Array[Double] = Array(capacity=m)
  let y_hi : Array[Double] = Array(capacity=m)
  match mode {
    SmoothMethod::Ols => {
      let mut mx = 0.0
      let mut my = 0.0
      for i in 0..<n {
        mx = mx + xs[i]
        my = my + ys[i]
      }
      mx = mx / n.to_double()
      my = my / n.to_double()
      let mut sxx = 0.0
      let mut sxy = 0.0
      for i in 0..<n {
        let dx = xs[i] - mx
        sxx = sxx + dx * dx
        sxy = sxy + dx * (ys[i] - my)
      }
      let slope = if sxx > 1.0e-15 { sxy / sxx } else { 0.0 }
      let intercept = my - slope * mx
      let mut rss = 0.0
      for i in 0..<n {
        let e = ys[i] - (intercept + slope * xs[i])
        rss = rss + e * e
      }
      let s2 = if n > 2 { rss / (n - 2).to_double() } else { 0.0 }
      for i in 0..<m {
        let x = lo + span * i.to_double() / (m - 1).to_double()
        let y = intercept + slope * x
        let lev = if sxx > 1.0e-15 {
          1.0 / n.to_double() + (x - mx) * (x - mx) / sxx
        } else {
          1.0 / n.to_double()
        }
        let err = 1.96 * (s2 * lev).sqrt()
        fxs.push(x)
        fys.push(y)
        y_lo.push(y - err)
        y_hi.push(y + err)
      }
    }
    SmoothMethod::Loess(bw_span) => {
      let xs_n = xs[0:n].to_owned()
      let ys_n = ys[0:n].to_owned()
      for i in 0..<m {
        let x = lo + span * i.to_double() / (m - 1).to_double()
        let (y, err) = loess_eval(xs_n, ys_n, x, bw_span)
        fxs.push(x)
        fys.push(y)
        y_lo.push(y - 1.96 * err)
        y_hi.push(y + 1.96 * err)
      }
    }
  }
  if se {
    let band_col = color.map(fn(c) { c.with_alpha(0.2) })
    ignore(
      self.geom_ribbon(fxs, y_lo, y_hi, name="\{name} se", color?=band_col),
    )
  }
  self.geom_line(fxs, fys, name~, color?)
}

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
      // Edges: bottom (0: v00-v10), right (1: v10-v11), top (2: v01-v11), left (3: v00-v01)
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
