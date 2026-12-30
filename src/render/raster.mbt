// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn blend_px(
  buf : FixedArray[Byte],
  w : Int32,
  h : Int32,
  x : Int32,
  y : Int32,
  r : Int32,
  g : Int32,
  b : Int32,
  a : Double,
  clip : (Int32, Int32, Int32, Int32),
) -> Unit {
  if x < clip.0 ||
    x >= clip.2 ||
    y < clip.1 ||
    y >= clip.3 ||
    x < 0 ||
    x >= w ||
    y < 0 ||
    y >= h {
    return
  }
  let idx = (y * w + x) * 4
  let inv = 1.0 - a
  let nr = (buf[idx].to_int().to_double() * inv + r.to_double() * a)
    .round()
    .to_int()
  let ng = (buf[idx + 1].to_int().to_double() * inv + g.to_double() * a)
    .round()
    .to_int()
  let nb = (buf[idx + 2].to_int().to_double() * inv + b.to_double() * a)
    .round()
    .to_int()
  let clamp = fn(v : Int32) -> Byte {
    if v < 0 {
      b'\x00'
    } else if v > 255 {
      b'\xFF'
    } else {
      v.to_byte()
    }
  }
  buf[idx] = clamp(nr)
  buf[idx + 1] = clamp(ng)
  buf[idx + 2] = clamp(nb)
  buf[idx + 3] = b'\xFF'
}

///|
fn draw_line_soft(
  buf : FixedArray[Byte],
  w : Int32,
  h : Int32,
  x0 : Double,
  y0 : Double,
  x1 : Double,
  y1 : Double,
  col : @moonrgba.Color,
  lw : Double,
  clip : (Int32, Int32, Int32, Int32),
) -> Unit {
  let (r, g, b) = col.rgb8()
  let dx = x1 - x0
  let dy = y1 - y0
  let steps = dx.abs().max(dy.abs()).ceil().to_int().max(1)
  let rad = (lw * 0.5).floor().to_int()
  for s in 0..<=steps {
    let t = s.to_double() / steps.to_double()
    let px = (x0 + dx * t).round().to_int()
    let py = (y0 + dy * t).round().to_int()
    for oy in -rad..<=rad {
      for ox in -rad..<=rad {
        blend_px(buf, w, h, px + ox, py + oy, r, g, b, col.alpha, clip)
      }
    }
  }
}

///|
fn fill_poly_soft(
  buf : FixedArray[Byte],
  w : Int32,
  h : Int32,
  pts : Array[(Double, Double)],
  col : @moonrgba.Color,
  clip : (Int32, Int32, Int32, Int32),
) -> Unit {
  if pts.length() < 3 {
    return
  }
  let (r, g, b) = col.rgb8()
  let mut y_min = pts[0].1
  let mut y_max = pts[0].1
  for p in pts {
    if p.1 < y_min {
      y_min = p.1
    }
    if p.1 > y_max {
      y_max = p.1
    }
  }
  let iy0 = y_min.floor().to_int().max(clip.1)
  let iy1 = y_max.ceil().to_int().min(clip.3 - 1)
  for y in iy0..<=iy1 {
    let yf = y.to_double() + 0.5
    let xs : Array[Double] = []
    let n = pts.length()
    for i in 0..<n {
      let a = pts[i]
      let bb = pts[(i + 1) % n]
      if (a.1 <= yf && bb.1 > yf) || (bb.1 <= yf && a.1 > yf) {
        xs.push(a.0 + (yf - a.1) / (bb.1 - a.1) * (bb.0 - a.0))
      }
    }
    xs.sort()
    let mut k = 0
    while k + 1 < xs.length() {
      let ix0 = xs[k].ceil().to_int().max(clip.0)
      let ix1 = xs[k + 1].floor().to_int().min(clip.2 - 1)
      for x in ix0..<=ix1 {
        blend_px(buf, w, h, x, y, r, g, b, col.alpha, clip)
      }
      k = k + 2
    }
  }
}

///|
/// Rasterise a `@spec.PlotSpec` into packed RGBA8 pixels `[width * height * 4]`.
pub fn to_rgba(
  plot : @spec.PlotSpec,
  width~ : Int32 = 320,
  height~ : Int32 = 200,
) -> Bytes {
  let w = if width < 1 { 1 } else { width }
  let h = if height < 1 { 1 } else { height }
  let frame = render_frame(plot, width=w.to_double(), height=h.to_double())
  let buf = FixedArray::make(w * h * 4, b'\xFF')
  let (br, bg, bb) = frame.background.rgb8()
  for i in 0..<(w * h) {
    let idx = i * 4
    buf[idx] = br.to_byte()
    buf[idx + 1] = bg.to_byte()
    buf[idx + 2] = bb.to_byte()
    buf[idx + 3] = b'\xFF'
  }
  let clips : Array[(Int32, Int32, Int32, Int32)] = [(0, 0, w, h)]
  for cmd in frame.draw {
    let clip = clips[clips.length() - 1]
    match cmd {
      @surf.DrawCmd::PushClip(rect) => {
        let x0 = rect.origin.x.to_double().floor().to_int().max(clip.0)
        let y0 = rect.origin.y.to_double().floor().to_int().max(clip.1)
        let x1 = (rect.origin.x + rect.size.x)
          .to_double()
          .ceil()
          .to_int()
          .min(clip.2)
        let y1 = (rect.origin.y + rect.size.y)
          .to_double()
          .ceil()
          .to_int()
          .min(clip.3)
        clips.push((x0, y0, x1, y1))
      }
      @surf.DrawCmd::PopClip => if clips.length() > 1 { ignore(clips.pop()) }
      @surf.DrawCmd::Rect(rect~, fill~, stroke~, ..) => {
        let x0 = rect.origin.x.to_double().round().to_int()
        let y0 = rect.origin.y.to_double().round().to_int()
        let x1 = (rect.origin.x + rect.size.x).to_double().round().to_int()
        let y1 = (rect.origin.y + rect.size.y).to_double().round().to_int()
        if fill is Some(@surf.Fill::Solid(fc)) {
          let (r, g, b) = fc.rgb8()
          for y in y0.max(clip.1)..<y1.min(clip.3) {
            for x in x0.max(clip.0)..<x1.min(clip.2) {
              blend_px(buf, w, h, x, y, r, g, b, fc.alpha, clip)
            }
          }
        }
        if stroke is Some(st) {
          draw_line_soft(
            buf,
            w,
            h,
            x0.to_double(),
            y0.to_double(),
            x1.to_double(),
            y0.to_double(),
            st.color,
            st.width,
            clip,
          )
          draw_line_soft(
            buf,
            w,
            h,
            x1.to_double(),
            y0.to_double(),
            x1.to_double(),
            y1.to_double(),
            st.color,
            st.width,
            clip,
          )
          draw_line_soft(
            buf,
            w,
            h,
            x1.to_double(),
            y1.to_double(),
            x0.to_double(),
            y1.to_double(),
            st.color,
            st.width,
            clip,
          )
          draw_line_soft(
            buf,
            w,
            h,
            x0.to_double(),
            y1.to_double(),
            x0.to_double(),
            y0.to_double(),
            st.color,
            st.width,
            clip,
          )
        }
      }
      @surf.DrawCmd::Circle(cx~, cy~, r~, fill~, ..) =>
        if fill is Some(@surf.Fill::Solid(fc)) {
          let (cr, cg, cb) = fc.rgb8()
          let r2 = r * r
          let ir = r.ceil().to_int()
          let icx = cx.round().to_int()
          let icy = cy.round().to_int()
          for dy in -ir..<=ir {
            for dx in -ir..<=ir {
              if (dx * dx + dy * dy).to_double() <= r2 {
                blend_px(
                  buf,
                  w,
                  h,
                  icx + dx,
                  icy + dy,
                  cr,
                  cg,
                  cb,
                  fc.alpha,
                  clip,
                )
              }
            }
          }
        }
      @surf.DrawCmd::Path(ops~, fill~, stroke~) => {
        let sub : Array[(Double, Double)] = []
        let mut cur = (0.0, 0.0)
        for op in ops {
          match op {
            @surf.PathOp::MoveTo(x, y) => {
              if fill is Some(@surf.Fill::Solid(fc)) && sub.length() >= 3 {
                fill_poly_soft(buf, w, h, sub, fc, clip)
              }
              sub.clear()
              sub.push((x, y))
              cur = (x, y)
            }
            @surf.PathOp::LineTo(x, y) => {
              if stroke is Some(st) {
                draw_line_soft(
                  buf,
                  w,
                  h,
                  cur.0,
                  cur.1,
                  x,
                  y,
                  st.color,
                  st.width,
                  clip,
                )
              }
              sub.push((x, y))
              cur = (x, y)
            }
            @surf.PathOp::Close => {
              if !sub.is_empty() && stroke is Some(st) {
                draw_line_soft(
                  buf,
                  w,
                  h,
                  cur.0,
                  cur.1,
                  sub[0].0,
                  sub[0].1,
                  st.color,
                  st.width,
                  clip,
                )
              }
              if fill is Some(@surf.Fill::Solid(fc)) && sub.length() >= 3 {
                fill_poly_soft(buf, w, h, sub, fc, clip)
              }
              sub.clear()
            }
            _ => ()
          }
        }
        if fill is Some(@surf.Fill::Solid(fc)) && sub.length() >= 3 {
          fill_poly_soft(buf, w, h, sub, fc, clip)
        }
      }
      _ => ()
    }
  }
  Bytes::makei(w * h * 4, fn(i) { buf[i] })
}
