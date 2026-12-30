// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn pow10_floor(v : Double) -> Double {
  let mut step = 1.0
  if v <= 0.0 {
    return 1.0
  }
  while step * 10.0 <= v {
    step = step * 10.0
  }
  while step > v {
    step = step / 10.0
  }
  step
}

///|
/// Compute clean, human-readable axis tick values covering `[lo, hi]`.
pub fn nice_ticks(
  lo : Double,
  hi : Double,
  count~ : Int32 = 5,
) -> Array[Double] {
  let n = if count < 2 { 2 } else { count }
  let (a, b) = if lo == hi {
    (lo - 1.0, hi + 1.0)
  } else if lo < hi {
    (lo, hi)
  } else {
    (hi, lo)
  }
  let raw_step = (b - a) / (n - 1).to_double()
  let mag = pow10_floor(raw_step)
  let norm = raw_step / mag
  let nice_norm = if norm <= 1.5 {
    1.0
  } else if norm <= 3.0 {
    2.0
  } else if norm <= 7.0 {
    5.0
  } else {
    10.0
  }
  let step = nice_norm * mag
  let start = (a / step).floor() * step
  let ticks : Array[Double] = []
  let mut cur = start
  while cur <= b + step * 0.5 && ticks.length() < 32 {
    ticks.push(cur)
    cur = cur + step
  }
  ticks
}

///|
fn fmod_pos(x : Double, m : Double) -> Double {
  let r = x - (x / m).floor() * m
  if r < 0.0 {
    r + m
  } else {
    r
  }
}

///|
fn simplicity_score(
  q_idx : Int32,
  n_q : Int32,
  j : Int32,
  lmin : Double,
  lmax : Double,
  lstep : Double,
) -> Double {
  let eps = 1.0e-10
  let v = if fmod_pos(lmin, lstep) < eps && lmin <= 0.0 && lmax >= 0.0 {
    1.0
  } else {
    0.0
  }
  let i = (q_idx + 1).to_double()
  let n = n_q.to_double()
  1.0 - (i - 1.0) / (if n > 1.0 { n - 1.0 } else { 1.0 }) - j.to_double() + v
}

///|
fn coverage_score(
  dmin : Double,
  dmax : Double,
  lmin : Double,
  lmax : Double,
) -> Double {
  let span = dmax - dmin
  if span <= 0.0 {
    return 1.0
  }
  let a = dmax - lmax
  let b = dmin - lmin
  let denom = 0.1 * span
  1.0 - 0.5 * (a * a + b * b) / (denom * denom)
}

///|
fn density_score(
  k : Int32,
  m : Double,
  dmin : Double,
  dmax : Double,
  lmin : Double,
  lmax : Double,
) -> Double {
  let r = (k - 1).to_double() / (if lmax > lmin { lmax - lmin } else { 1.0 })
  let rt = (m - 1.0) / (if dmax > dmin { dmax - dmin } else { 1.0 })
  if r <= 0.0 || rt <= 0.0 {
    return 0.0
  }
  let a = r / rt
  let b = rt / r
  2.0 - (if a > b { a } else { b })
}

///|
/// Extended Wilkinson (Talbot, Lin & Hanrahan, IEEE InfoVis 2010) optimal axis ticks.
///
/// Jointly optimises simplicity, coverage, density and legibility weights while
/// guaranteeing termination for arbitrarily narrow, zero-crossing, or degenerate ranges.
pub fn extended_ticks(
  lo : Double,
  hi : Double,
  count~ : Int32 = 5,
) -> Array[Double] {
  let target = if count < 2 { 2 } else if count > 24 { 24 } else { count }
  let (dmin, dmax) = if !lo.is_finite() || !hi.is_finite() {
    (0.0, 1.0)
  } else if lo == hi {
    (lo - 1.0, hi + 1.0)
  } else if lo < hi {
    (lo, hi)
  } else {
    (hi, lo)
  }
  let span = dmax - dmin
  if span < 1.0e-15 {
    return [dmin, dmax]
  }
  let q_list : Array[Double] = [1.0, 5.0, 2.0, 2.5, 4.0, 3.0]
  let n_q = q_list.length()
  let w0 = 0.25
  let w1 = 0.2
  let w2 = 0.5
  let w3 = 0.05
  let m = target.to_double()
  let mut best_score = -2.0
  let mut best_min = dmin
  let mut best_max = dmax
  let mut best_step = span / (target - 1).to_double()
  for j in 1..<=4 {
    let jf = j.to_double()
    for qi in 0..<n_q {
      let q = q_list[qi]
      let sm = 1.0 - qi.to_double() / (n_q - 1).to_double() - (jf - 1.0)
      if w0 * sm + w1 + w2 + w3 < best_score {
        break
      }
      let k_lo = if target > 3 { 2 } else { 2 }
      let k_hi = target * 2 + 2
      for k in k_lo..<=k_hi {
        let kf = k.to_double()
        let dm = density_score(k, m, dmin, dmax, dmin, dmax)
        if w0 * sm + w1 + w2 * dm + w3 < best_score {
          continue
        }
        let delta = span / (kf + 1.0) / (jf * q)
        if delta <= 0.0 || !delta.is_finite() {
          continue
        }
        let z0 = @math.log10(delta).ceil()
        let mut z = z0
        let mut iter = 0
        while iter < 4 {
          let step = jf * q * @math.pow(10.0, z)
          if step <= 0.0 || !step.is_finite() {
            break
          }
          let min_start = (dmax / step).ceil() * jf - (kf - 1.0) * jf
          let max_start = (dmin / step).floor() * jf
          if min_start > max_start {
            z = z + 1.0
            iter = iter + 1
            continue
          }
          let s_lo = min_start.ceil().to_int()
          let s_hi = max_start.floor().to_int()
          let step_limit = if s_hi - s_lo > 24 { s_lo + 24 } else { s_hi }
          for start in s_lo..<=step_limit {
            let lmin = start.to_double() * (step / jf)
            let lmax = lmin + (kf - 1.0) * step
            let lstep = step
            let s = simplicity_score(qi, n_q, j, lmin, lmax, lstep)
            let c = coverage_score(dmin, dmax, lmin, lmax)
            let d = density_score(k, m, dmin, dmax, lmin, lmax)
            let leg = 0.85
            let score = w0 * s + w1 * c + w2 * d + w3 * leg
            if score > best_score &&
              lmin <= dmin + lstep * 1.0e-9 &&
              lmax >= dmax - lstep * 1.0e-9 {
              best_score = score
              best_min = lmin
              best_max = lmax
              best_step = lstep
            }
          }
          z = z + 1.0
          iter = iter + 1
        }
      }
    }
  }
  let out : Array[Double] = []
  let mut cur = best_min
  while cur <= best_max + best_step * 0.25 && out.length() < 32 {
    let clean = if cur.abs() < best_step * 1.0e-10 { 0.0 } else { cur }
    out.push(clean)
    cur = cur + best_step
  }
  if out.is_empty() {
    nice_ticks(dmin, dmax, count=target)
  } else {
    out
  }
}

///|
/// Compute multi-granularity calendar/clock tick timestamps in Unix seconds.
pub fn time_ticks(
  lo_secs : Double,
  hi_secs : Double,
  count~ : Int32 = 5,
) -> Array[Double] {
  let (a, b) = if lo_secs <= hi_secs {
    (lo_secs, hi_secs)
  } else {
    (hi_secs, lo_secs)
  }
  let span = if b - a <= 0.0 { 60.0 } else { b - a }
  let target = if count < 2 { 2.0 } else { count.to_double() }
  let ideal = span / target
  let steps : Array[Double] = [
    1.0, 5.0, 10.0, 30.0, 60.0, 300.0, 900.0, 1800.0, 3600.0, 10800.0, 21600.0, 43200.0,
    86400.0, 172800.0, 604800.0, 2592000.0, 7776000.0, 31536000.0,
  ]
  let mut step = steps[steps.length() - 1]
  for s in steps {
    if s >= ideal {
      step = s
      break
    }
  }
  let start = (a / step).floor() * step
  let out : Array[Double] = []
  let mut cur = start
  while cur <= b + step * 0.5 && out.length() < 32 {
    out.push(cur)
    cur = cur + step
  }
  if out.is_empty() {
    [a, b]
  } else {
    out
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
/// Format a Unix-second tick timestamp via `@moondate`.
pub fn format_time_tick(secs : Double, span_secs~ : Double = 3600.0) -> String {
  let s = secs.round().to_int64()
  let mom = @moondate.Instant::from_unix(s).to_moment()
  let t = mom.time()
  if span_secs >= 86400.0 * 365.0 {
    match mom.date() {
      Some(d) => "\{d.year}-\{pad2(d.month)}"
      None => "\{pad2(t.hour)}:\{pad2(t.minute)}:\{pad2(t.second)}"
    }
  } else if span_secs >= 86400.0 || s.abs() >= 86400L {
    match mom.date() {
      Some(d) => "\{d.year}-\{pad2(d.month)}-\{pad2(d.day)}"
      None => "\{pad2(t.hour)}:\{pad2(t.minute)}:\{pad2(t.second)}"
    }
  } else {
    "\{pad2(t.hour)}:\{pad2(t.minute)}:\{pad2(t.second)}"
  }
}
