// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Render a `@spec.PlotSpec` to ANSI terminal output via `moonsurf/tty` (Braille mode).
pub fn to_tty(
  plot : @spec.PlotSpec,
  cols~ : Int32 = 80,
  rows~ : Int32 = 24,
) -> String {
  let frame = render_frame(
    plot,
    width=(cols * 8).to_double(),
    height=(rows * 16).to_double(),
    cols~,
    rows~,
  )
  let b = @tty.TtyBackend::new(frame.viewport)
  try! @surf.Backend::present(b, frame)
  b.last_output()
}

///|
/// Map a 6-bit (`2x3`) mask to the corresponding Unicode Symbols for Legacy Computing Sextant glyph.
/// Bit layout: b0=(0,0), b1=(1,0), b2=(0,1), b3=(1,1), b4=(0,2), b5=(1,2).
pub fn sextant_char(mask : Int32) -> Char {
  let m = mask & 0x3F
  if m == 0 {
    ' '
  } else if m == 0x15 {
    '\u{258C}'
  } else if m == 0x2A {
    '\u{2590}'
  } else if m == 0x3F {
    '\u{2588}'
  } else {
    let mut offset = m - 1
    if m > 0x15 {
      offset = offset - 1
    }
    if m > 0x2A {
      offset = offset - 1
    }
    (0x1FB00 + offset).unsafe_to_char()
  }
}

///|
/// Render a `@spec.PlotSpec` as a dense `2x3` Unicode Sextant block chart for SSH/headless terminals.
pub fn to_tty_sextant(
  plot : @spec.PlotSpec,
  cols~ : Int32 = 60,
  rows~ : Int32 = 16,
) -> String {
  let c = if cols < 4 { 4 } else { cols }
  let r = if rows < 2 { 2 } else { rows }
  let pw = c * 2
  let ph = r * 3
  let grid = Array::make(pw * ph, false)
  let (x0, x1, y0, y1, _) = data_bounds(plot)
  for s in plot.series {
    let n = if s.xs.length() < s.ys.length() {
      s.xs.length()
    } else {
      s.ys.length()
    }
    for i in 0..<n {
      let gx = plot.x_scale
        .map(s.xs[i], x0, x1, 0.0, (pw - 1).to_double())
        .round()
        .to_int()
      let gy = plot.y_scale
        .map(s.ys[i], y0, y1, (ph - 1).to_double(), 0.0)
        .round()
        .to_int()
      if gx >= 0 && gx < pw && gy >= 0 && gy < ph {
        grid[gy * pw + gx] = true
      }
      if i > 0 &&
        (s.kind == @spec.GeomKind::Line || s.kind == @spec.GeomKind::Area) {
        let px = plot.x_scale
          .map(s.xs[i - 1], x0, x1, 0.0, (pw - 1).to_double())
          .round()
          .to_int()
        let py = plot.y_scale
          .map(s.ys[i - 1], y0, y1, (ph - 1).to_double(), 0.0)
          .round()
          .to_int()
        let steps = (gx - px).abs().max((gy - py).abs()).max(1)
        for k in 0..<=steps {
          let t = k.to_double() / steps.to_double()
          let ix = (px.to_double() + (gx - px).to_double() * t).round().to_int()
          let iy = (py.to_double() + (gy - py).to_double() * t).round().to_int()
          if ix >= 0 && ix < pw && iy >= 0 && iy < ph {
            grid[iy * pw + ix] = true
          }
        }
      }
    }
  }
  let out = StringBuilder()
  if !plot.title.is_empty() {
    out.write_string("\{plot.title}\n")
  }
  for row in 0..<r {
    for col in 0..<c {
      let mut mask = 0
      for sy in 0..<3 {
        for sx in 0..<2 {
          let x = col * 2 + sx
          let y = row * 3 + sy
          if grid[y * pw + x] {
            mask = mask | (1 << (sy * 2 + sx))
          }
        }
      }
      out.write_char(sextant_char(mask))
    }
    if row + 1 < r {
      out.write_char('\n')
    }
  }
  out.to_string()
}
