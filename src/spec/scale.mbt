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
    _ => nice_ticks(a, b, count~)
  }
}

///|
fn pad2(n : Int32) -> String {
  if n < 10 {
    "0\{n}"
  } else {
    "\{n}"
  }
}

///|
fn pad4(n : Int32) -> String {
  if n < 10 {
    "000\{n}"
  } else if n < 100 {
    "00\{n}"
  } else if n < 1000 {
    "0\{n}"
  } else {
    "\{n}"
  }
}

///|
/// Convert civil days since 1970-01-01 to `(year, month, day)` using Hinnant's algorithm.
fn civil_from_days(z_in : Int64) -> (Int32, Int32, Int32) {
  let z = z_in + 719468L
  let era = (if z >= 0L { z } else { z - 146096L }) / 146097L
  let doe = z - era * 146097L
  let yoe = (doe - doe / 1460L + doe / 36524L - doe / 146096L) / 365L
  let y = yoe + era * 400L
  let doy = doe - (365L * yoe + yoe / 4L - yoe / 100L)
  let mp = (5L * doy + 2L) / 153L
  let d = doy - (153L * mp + 2L) / 5L + 1L
  let m = mp + (if mp < 10L { 3L } else { -9L })
  let year = y + (if m <= 2L { 1L } else { 0L })
  (year.to_int(), m.to_int(), d.to_int())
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
    Time => {
      let secs = value.round().to_int64()
      let day_secs = 86400L
      let mut days = secs / day_secs
      let mut rem = secs % day_secs
      if rem < 0L {
        rem = rem + day_secs
        days = days - 1L
      }
      if secs.abs() >= day_secs {
        let (y, m, d) = civil_from_days(days)
        "\{pad4(y)}-\{pad2(m)}-\{pad2(d)}"
      } else {
        let h = (rem / 3600L).to_int()
        let mi = (rem % 3600L / 60L).to_int()
        let s = (rem % 60L).to_int()
        "\{pad2(h)}:\{pad2(mi)}:\{pad2(s)}"
      }
    }
    _ => format_compact(value)
  }
}
