// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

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
/// Add a confidence error band between `ymin` and `ymax` (`GeomKind::ErrorBand`).
pub fn Plot::geom_errorband(
  self : Plot,
  xs : Array[Double],
  ymin : Array[Double],
  ymax : Array[Double],
  name~ : String = "errorband",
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
  self.add_series(
    name,
    @spec.GeomKind::ErrorBand,
    pxs,
    pys,
    [],
    color,
    1.0,
    0.0,
  )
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
/// Add a financial OHLC candlestick chart encoding 4-tuples `(open, high, low, close)` per period.
pub fn Plot::geom_candlestick(
  self : Plot,
  xs : Array[Double],
  opens : Array[Double],
  highs : Array[Double],
  lows : Array[Double],
  closes : Array[Double],
  labels~ : Array[String] = [],
  name~ : String = "candlestick",
  color? : @moonrgba.Color,
) -> Plot {
  let n = [
    xs.length(),
    opens.length(),
    highs.length(),
    lows.length(),
    closes.length(),
  ].fold(init=xs.length(), fn(acc, v) { if v < acc { v } else { acc } })
  let cxs : Array[Double] = Array(capacity=n * 4)
  let cys : Array[Double] = Array(capacity=n * 4)
  for i in 0..<n {
    cxs.push(xs[i])
    cys.push(opens[i])
    cxs.push(xs[i])
    cys.push(highs[i])
    cxs.push(xs[i])
    cys.push(lows[i])
    cxs.push(xs[i])
    cys.push(closes[i])
  }
  if !labels.is_empty() {
    self.x_sc = @spec.Scale::Band(labels)
  }
  self.add_series(
    name,
    @spec.GeomKind::Candlestick,
    cxs,
    cys,
    labels,
    color,
    1.5,
    0.0,
  )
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
