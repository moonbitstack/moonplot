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
fn halton(index : Int32, base : Int32) -> Double {
  let mut f = 1.0
  let mut r = 0.0
  let mut i = index
  let b = base.to_double()
  while i > 0 {
    f = f / b
    r = r + f * (i % base).to_double()
    i = i / base
  }
  r
}

///|
/// Add a raincloud plot combining a right half-violin, compact boxplot, and deterministic jittered points.
pub fn Plot::geom_raincloud(
  self : Plot,
  groups : Array[(String, Array[Double])],
  width~ : Double = 0.35,
  grid_points~ : Int32 = 32,
  name~ : String = "raincloud",
  color? : @moonrgba.Color,
) -> Plot {
  let labels : Array[String] = []
  let b_xs : Array[Double] = []
  let b_ys : Array[Double] = []
  let j_xs : Array[Double] = []
  let j_ys : Array[Double] = []
  for i in 0..<groups.length() {
    let (lbl, vals) = groups[i]
    labels.push(lbl)
    if vals.is_empty() {
      continue
    }
    let cx = i.to_double()
    let (y_grid, dens) = gaussian_kde(vals, grid_points~)
    let mut peak = 0.0
    for d in dens {
      if d > peak {
        peak = d
      }
    }
    let scale = if peak > 0.0 { width / peak } else { 0.0 }
    let v_xs : Array[Double] = Array(capacity=y_grid.length() + 2)
    let v_ys : Array[Double] = Array(capacity=y_grid.length() + 2)
    for j in 0..<y_grid.length() {
      v_xs.push(cx + 0.04 + dens[j] * scale)
      v_ys.push(y_grid[j])
    }
    for j = y_grid.length() - 1; j >= 0; j = j - 1 {
      v_xs.push(cx + 0.04)
      v_ys.push(y_grid[j])
    }
    ignore(
      self.add_series(
        if groups.length() == 1 {
          name
        } else {
          lbl
        },
        @spec.GeomKind::Raincloud,
        v_xs,
        v_ys,
        [lbl],
        color,
        1.2,
        0.0,
      ),
    )
    let f = five_number_summary(vals)
    b_xs.push(cx)
    b_ys.push(f.whisker_lo)
    b_xs.push(cx)
    b_ys.push(f.q1)
    b_xs.push(cx)
    b_ys.push(f.median)
    b_xs.push(cx)
    b_ys.push(f.q3)
    b_xs.push(cx)
    b_ys.push(f.whisker_hi)
    for j in 0..<vals.length() {
      let jitter = -0.08 - halton(j + 1, 2) * (width * 0.7)
      j_xs.push(cx + jitter)
      j_ys.push(vals[j])
    }
  }
  if !b_xs.is_empty() {
    ignore(
      self.add_series(
        "\{name} box",
        @spec.GeomKind::BoxPlot,
        b_xs,
        b_ys,
        labels,
        color,
        1.2,
        0.0,
      ),
    )
  }
  if !j_xs.is_empty() {
    ignore(
      self.add_series(
        "\{name} points",
        @spec.GeomKind::Scatter,
        j_xs,
        j_ys,
        [],
        color,
        1.0,
        2.5,
      ),
    )
  }
  self.x_sc = @spec.Scale::Band(labels)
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
