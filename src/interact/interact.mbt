// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Computed panel geometry and data domain matching `render_frame`.
#derive(Debug)
pub(all) struct ViewportLayout {
  pad_l : Double
  pad_t : Double
  plot_w : Double
  plot_h : Double
  x0 : Double
  x1 : Double
  y0 : Double
  y1 : Double
  x_scale : @spec.Scale
  y_scale : @spec.Scale
}

///|
/// Compute the exact screen layout and data domain of a `PlotSpec`.
pub fn layout_of(
  plot : @spec.PlotSpec,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
) -> ViewportLayout {
  let pad_l = 56.0
  let pad_r = 22.0
  let pad_t = if plot.title.is_empty() { 20.0 } else { 52.0 }
  let pad_b = 36.0
  let plot_w = if width - pad_l - pad_r > 40.0 {
    width - pad_l - pad_r
  } else {
    40.0
  }
  let plot_h = if height - pad_t - pad_b > 40.0 {
    height - pad_t - pad_b
  } else {
    40.0
  }
  let mut min_x = 0.0
  let mut max_x = 1.0
  let mut min_y = 0.0
  let mut max_y = 1.0
  let mut has_x = false
  let mut has_y = false
  let mut has_bars = false
  for s in plot.series {
    for x in s.xs {
      if !has_x {
        min_x = x
        max_x = x
        has_x = true
      } else {
        if x < min_x {
          min_x = x
        }
        if x > max_x {
          max_x = x
        }
      }
    }
    for y in s.ys {
      if !has_y {
        min_y = y
        max_y = y
        has_y = true
      } else {
        if y < min_y {
          min_y = y
        }
        if y > max_y {
          max_y = y
        }
      }
    }
    match s.kind {
      @spec.GeomKind::Bar | @spec.GeomKind::Histogram => {
        has_bars = true
        if min_y > 0.0 {
          min_y = 0.0
        }
      }
      _ => ()
    }
  }
  if has_bars {
    min_x = min_x - 0.65
    max_x = max_x + 0.65
    max_y = if max_y > 0.0 { max_y * 1.1 } else { 1.0 }
  }
  if max_x == min_x {
    max_x = min_x + 1.0
  }
  if max_y == min_y {
    max_y = min_y + 1.0
  }
  {
    pad_l,
    pad_t,
    plot_w,
    plot_h,
    x0: min_x,
    x1: max_x,
    y0: min_y,
    y1: max_y,
    x_scale: plot.x_scale,
    y_scale: plot.y_scale,
  }
}

///|
/// Project a data coordinate `(x, y)` to screen pixels `(px, py)`.
pub fn data_to_screen(
  layout : ViewportLayout,
  x : Double,
  y : Double,
) -> (Double, Double) {
  let px = layout.x_scale.map(
    x,
    layout.x0,
    layout.x1,
    layout.pad_l,
    layout.pad_l + layout.plot_w,
  )
  let py = layout.y_scale.map(
    y,
    layout.y0,
    layout.y1,
    layout.pad_t + layout.plot_h,
    layout.pad_t,
  )
  (px, py)
}

///|
/// Invert a screen pixel coordinate `(px, py)` back into data space `(x, y)`.
pub fn screen_to_data(
  layout : ViewportLayout,
  px : Double,
  py : Double,
) -> (Double, Double) {
  let x = layout.x_scale.invert(
    px,
    layout.x0,
    layout.x1,
    layout.pad_l,
    layout.pad_l + layout.plot_w,
  )
  let y = layout.y_scale.invert(
    py,
    layout.y0,
    layout.y1,
    layout.pad_t + layout.plot_h,
    layout.pad_t,
  )
  (x, y)
}

///|
/// Nearest datum matched by `hit_test`.
#derive(Debug)
pub(all) struct HitResult {
  series_idx : Int32
  point_idx : Int32
  series_name : String
  x : Double
  y : Double
  label : String
  distance_px : Double
}

///|
/// Hit-test a pointer position against all series points and bar rectangles.
pub fn hit_test(
  plot : @spec.PlotSpec,
  px : Double,
  py : Double,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
  max_radius~ : Double = 14.0,
) -> HitResult? {
  let layout = layout_of(plot, width~, height~)
  let mut best : HitResult? = None
  let mut best_dist = max_radius
  for si in 0..<plot.series.length() {
    let s = plot.series[si]
    let count = if s.xs.length() < s.ys.length() {
      s.xs.length()
    } else {
      s.ys.length()
    }
    match s.kind {
      @spec.GeomKind::Bar | @spec.GeomKind::Histogram => {
        let bw = if count > 1 {
          layout.plot_w / (count.to_double() + 1.3) * 0.58
        } else {
          28.0
        }
        let (_, base_py) = data_to_screen(layout, layout.x0, layout.y0)
        for pi in 0..<count {
          let (cx, top_py) = data_to_screen(layout, s.xs[pi], s.ys[pi])
          let y_lo = if top_py < base_py { top_py } else { base_py }
          let y_hi = if top_py < base_py { base_py } else { top_py }
          let half_w = bw * 0.5
          if px >= cx - half_w && px <= cx + half_w && py >= y_lo && py <= y_hi {
            let cy = (y_lo + y_hi) * 0.5
            let d = ((px - cx) * (px - cx) + (py - cy) * (py - cy)).sqrt()
            let lbl = if pi < s.labels.length() { s.labels[pi] } else { "" }
            if best is None || d <= best_dist {
              best_dist = d
              best = Some({
                series_idx: si,
                point_idx: pi,
                series_name: s.name,
                x: s.xs[pi],
                y: s.ys[pi],
                label: lbl,
                distance_px: d,
              })
            }
          }
        }
      }
      _ =>
        for pi in 0..<count {
          let (sx, sy) = data_to_screen(layout, s.xs[pi], s.ys[pi])
          let d = ((px - sx) * (px - sx) + (py - sy) * (py - sy)).sqrt()
          if d <= best_dist {
            best_dist = d
            let lbl = if pi < s.labels.length() { s.labels[pi] } else { "" }
            best = Some({
              series_idx: si,
              point_idx: pi,
              series_name: s.name,
              x: s.xs[pi],
              y: s.ys[pi],
              label: lbl,
              distance_px: d,
            })
          }
        }
    }
  }
  best
}

///|
/// Rectangular brush selection summary in data space with matching `(series, point)` indices.
#derive(Debug)
pub(all) struct BrushBox {
  x_min : Double
  x_max : Double
  y_min : Double
  y_max : Double
  indices : Array[(Int32, Int32)]
}

///|
/// Select all `(series_idx, point_idx)` points falling inside screen rectangle `[px0, px1] x [py0, py1]`.
pub fn brush_select(
  plot : @spec.PlotSpec,
  px0 : Double,
  py0 : Double,
  px1 : Double,
  py1 : Double,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
) -> BrushBox {
  let layout = layout_of(plot, width~, height~)
  let (d0x, d0y) = screen_to_data(layout, px0, py0)
  let (d1x, d1y) = screen_to_data(layout, px1, py1)
  let x_min = if d0x <= d1x { d0x } else { d1x }
  let x_max = if d0x <= d1x { d1x } else { d0x }
  let y_min = if d0y <= d1y { d0y } else { d1y }
  let y_max = if d0y <= d1y { d1y } else { d0y }
  let indices : Array[(Int32, Int32)] = []
  for si in 0..<plot.series.length() {
    let s = plot.series[si]
    let count = if s.xs.length() < s.ys.length() {
      s.xs.length()
    } else {
      s.ys.length()
    }
    for pi in 0..<count {
      let x = s.xs[pi]
      let y = s.ys[pi]
      if x >= x_min && x <= x_max && y >= y_min && y <= y_max {
        indices.push((si, pi))
      }
    }
  }
  { x_min, x_max, y_min, y_max, indices, }
}

///|
/// Updated data-space domain after a zoom/pan gesture.
#derive(Debug)
pub(all) struct ViewDomain {
  x0 : Double
  x1 : Double
  y0 : Double
  y1 : Double
}

///|
/// Compute the zoomed and panned data domain keeping `(anchor_px, anchor_py)` fixed under zooming.
pub fn zoom_pan(
  layout : ViewportLayout,
  zoom_factor~ : Double = 1.0,
  anchor_px? : Double,
  anchor_py? : Double,
  pan_dx_px~ : Double = 0.0,
  pan_dy_px~ : Double = 0.0,
) -> ViewDomain {
  let z = if zoom_factor > 1.0e-6 { zoom_factor } else { 1.0 }
  let ax_px = match anchor_px {
    Some(v) => v
    None => layout.pad_l + layout.plot_w * 0.5
  }
  let ay_px = match anchor_py {
    Some(v) => v
    None => layout.pad_t + layout.plot_h * 0.5
  }
  let t_x0 = layout.x_scale.transform(layout.x0)
  let t_x1 = layout.x_scale.transform(layout.x1)
  let t_y0 = layout.y_scale.transform(layout.y0)
  let t_y1 = layout.y_scale.transform(layout.y1)
  let ux = (ax_px - layout.pad_l) / layout.plot_w
  let uy = (layout.pad_t + layout.plot_h - ay_px) / layout.plot_h
  let tx_anchor = t_x0 + ux * (t_x1 - t_x0)
  let ty_anchor = t_y0 + uy * (t_y1 - t_y0)
  let new_tx_span = (t_x1 - t_x0) / z
  let new_ty_span = (t_y1 - t_y0) / z
  let pan_tx = -pan_dx_px / layout.plot_w * new_tx_span
  let pan_ty = pan_dy_px / layout.plot_h * new_ty_span
  let nx0 = tx_anchor - ux * new_tx_span + pan_tx
  let nx1 = nx0 + new_tx_span
  let ny0 = ty_anchor - uy * new_ty_span + pan_ty
  let ny1 = ny0 + new_ty_span
  {
    x0: layout.x_scale.inverse_transform(nx0),
    x1: layout.x_scale.inverse_transform(nx1),
    y0: layout.y_scale.inverse_transform(ny0),
    y1: layout.y_scale.inverse_transform(ny1),
  }
}
