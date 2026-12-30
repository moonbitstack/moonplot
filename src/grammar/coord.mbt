// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Coordinate system transform mode.
#derive(Eq, Debug)
pub(all) enum CoordMode {
  Cartesian
  Flip
  Polar
}

///|
/// Swap X and Y coordinates and labels on a `PlotSpec` (`coord_flip`).
pub fn coord_flip(spec : @spec.PlotSpec) -> @spec.PlotSpec {
  let flipped : Array[@spec.Series] = Array(capacity=spec.series.length())
  for s in spec.series {
    flipped.push({
      name: s.name,
      kind: s.kind,
      xs: s.ys.copy(),
      ys: s.xs.copy(),
      labels: s.labels.copy(),
      color: s.color,
      stroke_width: s.stroke_width,
      point_radius: s.point_radius,
    })
  }
  {
    title: spec.title,
    subtitle: spec.subtitle,
    x_label: spec.y_label,
    y_label: spec.x_label,
    x_scale: spec.y_scale,
    y_scale: spec.x_scale,
    theme: spec.theme,
    series: flipped,
  }
}

///|
/// Project a `PlotSpec` from `(angle, radius)` into Cartesian polar coordinates `(r cos theta, r sin theta)`.
pub fn coord_polar(spec : @spec.PlotSpec) -> @spec.PlotSpec {
  let out : Array[@spec.Series] = Array(capacity=spec.series.length())
  for s in spec.series {
    let n = if s.xs.length() < s.ys.length() {
      s.xs.length()
    } else {
      s.ys.length()
    }
    let mut x_lo = 0.0
    let mut x_hi = 1.0
    if n > 0 {
      x_lo = s.xs[0]
      x_hi = s.xs[0]
      for i in 0..<n {
        if s.xs[i] < x_lo {
          x_lo = s.xs[i]
        }
        if s.xs[i] > x_hi {
          x_hi = s.xs[i]
        }
      }
    }
    let span = if x_hi > x_lo { x_hi - x_lo } else { 1.0 }
    let pxs : Array[Double] = Array(capacity=n)
    let pys : Array[Double] = Array(capacity=n)
    for i in 0..<n {
      let theta = 2.0 * @math.PI * (s.xs[i] - x_lo) / span
      let r = s.ys[i]
      pxs.push(r * @math.cos(theta))
      pys.push(r * @math.sin(theta))
    }
    let next_kind = match s.kind {
      @spec.GeomKind::Bar => @spec.GeomKind::Area
      other => other
    }
    out.push({
      name: s.name,
      kind: next_kind,
      xs: pxs,
      ys: pys,
      labels: s.labels.copy(),
      color: s.color,
      stroke_width: s.stroke_width,
      point_radius: s.point_radius,
    })
  }
  {
    title: spec.title,
    subtitle: spec.subtitle,
    x_label: "",
    y_label: "",
    x_scale: @spec.Scale::Linear,
    y_scale: @spec.Scale::Linear,
    theme: spec.theme,
    series: out,
  }
}

///|
/// Flip X and Y axes on this builder's current layers.
pub fn Plot::coord_flip(self : Plot) -> Plot {
  let flipped = coord_flip(self.spec())
  let p = Plot::new(theme=flipped.theme)
  p.title_text = flipped.title
  p.subtitle_text = flipped.subtitle
  p.x_lbl = flipped.x_label
  p.y_lbl = flipped.y_label
  p.x_sc = flipped.x_scale
  p.y_sc = flipped.y_scale
  for s in flipped.series {
    p.items.push(s)
  }
  p
}

///|
/// Convert this builder's current layers into polar Cartesian coordinates.
pub fn Plot::coord_polar(self : Plot) -> Plot {
  let polar = coord_polar(self.spec())
  let p = Plot::new(theme=polar.theme)
  p.title_text = polar.title
  p.subtitle_text = polar.subtitle
  p.x_lbl = polar.x_label
  p.y_lbl = polar.y_label
  p.x_sc = polar.x_scale
  p.y_sc = polar.y_scale
  for s in polar.series {
    p.items.push(s)
  }
  p
}

///|
/// Add a multi-axis polar spider/radar polygon series normalised to `[0, max_val]`.
pub fn Plot::geom_radar(
  self : Plot,
  axes : Array[String],
  values : Array[Double],
  max_val? : Double,
  name~ : String = "radar",
  color? : @moonrgba.Color,
) -> Plot {
  let n = if axes.length() < values.length() {
    axes.length()
  } else {
    values.length()
  }
  if n < 3 {
    return self
  }
  let ceil = match max_val {
    Some(m) => if m > 0.0 { m } else { 1.0 }
    None => {
      let mut mx = 1.0
      for i in 0..<n {
        if values[i] > mx {
          mx = values[i]
        }
      }
      mx
    }
  }
  let pxs : Array[Double] = Array(capacity=n + 1)
  let pys : Array[Double] = Array(capacity=n + 1)
  let two_pi = 2.0 * @math.PI
  let start = -@math.PI * 0.5
  for i in 0..<n {
    let theta = start + two_pi * i.to_double() / n.to_double()
    let r = if values[i] < 0.0 { 0.0 } else { values[i] / ceil }
    pxs.push(r * @math.cos(theta))
    pys.push(r * @math.sin(theta))
  }
  pxs.push(pxs[0])
  pys.push(pys[0])
  self.add_series(name, @spec.GeomKind::Radar, pxs, pys, axes, color, 2.0, 3.0)
}
