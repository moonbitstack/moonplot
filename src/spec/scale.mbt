// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn symlog_thresh(lt : Double) -> Double {
  if lt > 0.0 {
    lt
  } else {
    1.0
  }
}

///|
fn quantile_forward(bps : Array[Double], v : Double) -> Double {
  let n = bps.length()
  if n < 2 {
    return v
  }
  if v <= bps[0] {
    return 0.0
  }
  if v >= bps[n - 1] {
    return 1.0
  }
  let mut lo = 0
  let mut hi = n - 1
  while lo + 1 < hi {
    let mid = (lo + hi) / 2
    if bps[mid] <= v {
      lo = mid
    } else {
      hi = mid
    }
  }
  let a = bps[lo]
  let b = bps[hi]
  let frac = if b == a { 0.0 } else { (v - a) / (b - a) }
  (lo.to_double() + frac) / (n - 1).to_double()
}

///|
fn quantile_inverse(bps : Array[Double], t : Double) -> Double {
  let n = bps.length()
  if n == 0 {
    return t
  }
  if n == 1 {
    return bps[0]
  }
  let clamped = if t <= 0.0 { 0.0 } else if t >= 1.0 { 1.0 } else { t }
  let pos = clamped * (n - 1).to_double()
  let idx = pos.floor().to_int()
  let i0 = if idx >= n - 1 { n - 2 } else { idx }
  let frac = pos - i0.to_double()
  bps[i0] + frac * (bps[i0 + 1] - bps[i0])
}

///|
fn threshold_bucket(bps : Array[Double], v : Double) -> Double {
  let mut idx = 0
  for bp in bps {
    if v >= bp {
      idx = idx + 1
    }
  }
  idx.to_double()
}

///|
/// Forward-transform a data value into the scale's linearised space.
pub fn Scale::transform(self : Scale, v : Double) -> Double {
  match self {
    Linear | Ordinal | Band(_) | Time => v
    Log | Log10 => {
      let safe = if v > 1.0e-300 { v } else { 1.0e-300 }
      @math.log10(safe)
    }
    Symlog(linthresh) => {
      let lt = symlog_thresh(linthresh)
      let mag = @math.log10(1.0 + v.abs() / lt)
      if v < 0.0 {
        -mag
      } else {
        mag
      }
    }
    Sqrt => if v >= 0.0 { v.sqrt() } else { -(-v).sqrt() }
    Quantile(bps) => quantile_forward(bps, v)
    Threshold(bps) => threshold_bucket(bps, v)
    Custom(tr) => tr.transform(v)
  }
}

///|
/// Inverse-transform a value from linearised scale space back into data space.
pub fn Scale::inverse_transform(self : Scale, t : Double) -> Double {
  match self {
    Linear | Ordinal | Band(_) | Time => t
    Log | Log10 => @math.pow(10.0, t)
    Symlog(linthresh) => {
      let lt = symlog_thresh(linthresh)
      let mag = lt * (@math.pow(10.0, t.abs()) - 1.0)
      if t < 0.0 {
        -mag
      } else {
        mag
      }
    }
    Sqrt => if t >= 0.0 { t * t } else { -(t * t) }
    Quantile(bps) => quantile_inverse(bps, t)
    Threshold(bps) => {
      let idx = t.round().to_int()
      if bps.is_empty() {
        t
      } else if idx <= 0 {
        bps[0]
      } else if idx >= bps.length() {
        bps[bps.length() - 1]
      } else {
        bps[idx]
      }
    }
    Custom(tr) => tr.inverse_transform(t)
  }
}

///|
/// Map a data value in `[domain_lo, domain_hi]` to `[range_lo, range_hi]`.
pub fn Scale::map(
  self : Scale,
  value : Double,
  domain_lo : Double,
  domain_hi : Double,
  range_lo : Double,
  range_hi : Double,
) -> Double {
  let t_lo = self.transform(domain_lo)
  let t_hi = self.transform(domain_hi)
  let t_v = self.transform(value)
  let span = t_hi - t_lo
  if span == 0.0 {
    return (range_lo + range_hi) * 0.5
  }
  range_lo + (t_v - t_lo) / span * (range_hi - range_lo)
}

///|
/// Invert a pixel coordinate in `[range_lo, range_hi]` back into data space.
pub fn Scale::invert(
  self : Scale,
  pixel : Double,
  domain_lo : Double,
  domain_hi : Double,
  range_lo : Double,
  range_hi : Double,
) -> Double {
  let r_span = range_hi - range_lo
  if r_span == 0.0 {
    return domain_lo
  }
  let u = (pixel - range_lo) / r_span
  let t_lo = self.transform(domain_lo)
  let t_hi = self.transform(domain_hi)
  self.inverse_transform(t_lo + u * (t_hi - t_lo))
}

///|
/// Compute readable tick locations in data space for this scale.
pub fn Scale::ticks(
  self : Scale,
  lo : Double,
  hi : Double,
  count~ : Int32 = 5,
) -> Array[Double] {
  let (a, b) = if lo <= hi { (lo, hi) } else { (hi, lo) }
  match self {
    Band(cats) => {
      let out : Array[Double] = Array(capacity=cats.length())
      for i in 0..<cats.length() {
        out.push(i.to_double())
      }
      out
    }
    Time => time_ticks(a, b, count~)
    Quantile(bps) =>
      if bps.is_empty() {
        extended_ticks(a, b, count~)
      } else {
        bps.copy()
      }
    Threshold(bps) =>
      if bps.is_empty() {
        extended_ticks(a, b, count~)
      } else {
        bps.copy()
      }
    Log | Log10 => {
      let sa = if a > 1.0e-300 { a } else { 1.0e-300 }
      let sb = if b > sa { b } else { sa * 10.0 }
      let e_lo = @math.log10(sa).floor().to_int()
      let e_hi = @math.log10(sb).ceil().to_int()
      let span = e_hi - e_lo
      let step = if span <= count + 1 {
        1
      } else {
        let raw = span / (if count < 2 { 2 } else { count })
        if raw < 1 {
          1
        } else {
          raw
        }
      }
      let out : Array[Double] = []
      let mut e = e_lo
      while e <= e_hi && out.length() < 32 {
        out.push(@math.pow(10.0, e.to_double()))
        e = e + step
      }
      if out.is_empty() {
        out.push(sa)
      }
      out
    }
    Symlog(linthresh) => {
      let lt = symlog_thresh(linthresh)
      let t_lo = self.transform(a)
      let t_hi = self.transform(b)
      let t_ticks = nice_ticks(t_lo, t_hi, count~)
      let out : Array[Double] = []
      let mut has_zero = false
      for tv in t_ticks {
        let dv = self.inverse_transform(tv)
        if dv.abs() < lt * 1.0e-9 {
          if !has_zero {
            out.push(0.0)
            has_zero = true
          }
        } else {
          out.push(dv)
        }
      }
      if a < 0.0 && b > 0.0 && !has_zero {
        out.push(0.0)
        out.sort()
      }
      out
    }
    _ => extended_ticks(a, b, count~)
  }
}

///|
fn format_compact(v : Double) -> String {
  if v.abs() < 1.0e-12 {
    return "0"
  }
  let rounded = v.round()
  if (v - rounded).abs() < 1.0e-9 && v.abs() < 1.0e12 {
    return "\{rounded.to_int64()}"
  }
  let scaled = (v * 1000.0).round() / 1000.0
  "\{scaled}"
}

///|
/// Format a numeric tick value according to this scale's display conventions.
pub fn Scale::format_tick(self : Scale, value : Double) -> String {
  match self {
    Band(cats) => {
      let idx = value.round().to_int()
      if idx >= 0 && idx < cats.length() {
        cats[idx]
      } else {
        ""
      }
    }
    Time => format_time_tick(value)
    _ => format_compact(value)
  }
}
