// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// 3D surface grid rendered via `moonsurf.Pass3D` plus isometric 2D mesh fallback.
pub(all) struct Surface3D {
  title : String
  rows : Int32
  cols : Int32
  heights : Array[Double]
  theme : @spec.PlotTheme
}

///|
/// Build a `Surface3D` specification.
pub fn Surface3D::new(
  rows : Int32,
  cols : Int32,
  heights : Array[Double],
  title~ : String = "Surface 3D",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> Surface3D {
  { title, rows, cols, heights, theme, }
}

///|
/// Render the 3D surface to a `moonsurf.Frame` containing a `Pass3D` slot and painter-sorted isometric quads.
pub fn Surface3D::to_frame(
  self : Surface3D,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
) -> @surf.Frame {
  let vp = @surf.Viewport::new(width, height)
  let box_w = if width > 48.0 { width - 48.0 } else { width }
  let box_h = if height > 48.0 { height - 48.0 } else { height }
  let box = @moonmath.Rect::new(
    @moonmath.Vec2::new(Float::from_double(24.0), Float::from_double(24.0)),
    @moonmath.Vec2::new(Float::from_double(box_w), Float::from_double(box_h)),
  )
  let draw : Array[@surf.DrawCmd] = []
  if !self.title.is_empty() {
    draw.push(
      @surf.DrawCmd::TextRun(
        x=24.0,
        y=22.0,
        text=self.title,
        size=14.0,
        font="sans-serif",
        color=self.theme.text,
        align=@surf.Align::Start,
      ),
    )
  }
  let mut z_min = 0.0
  let mut z_max = 1.0
  if !self.heights.is_empty() {
    z_min = self.heights[0]
    z_max = self.heights[0]
    for z in self.heights {
      if z < z_min {
        z_min = z
      }
      if z > z_max {
        z_max = z
      }
    }
  }
  let z_span = if z_max > z_min { z_max - z_min } else { 1.0 }
  let span_rc = if self.rows + self.cols > 2 {
    (self.rows + self.cols - 2).to_double()
  } else {
    2.0
  }
  let step_x = (width - 96.0) / span_rc
  let step_y = (height - 115.0) / span_rc
  let step = if step_x < step_y * 1.9 { step_x } else { step_y * 1.9 }
  let z_amp = (height - 96.0) * 0.42
  let r_mid = (self.rows - 1).to_double() * 0.5
  let c_mid = (self.cols - 1).to_double() * 0.5
  let cx = width * 0.5
  let cy = height * 0.62

  let project = fn(r : Int32, c : Int32) -> (Double, Double, Double) {
    let idx = r * self.cols + c
    let raw = if idx >= 0 && idx < self.heights.length() {
      self.heights[idx]
    } else {
      z_min
    }
    let zn = (raw - z_min) / z_span
    let dr = r.to_double() - r_mid
    let dc = c.to_double() - c_mid
    let sx = cx + (dc - dr) * step
    let sy = cy + (dc + dr) * step * 0.46 - zn * z_amp
    (sx, sy, zn)
  }

  let base_c = self.theme.palette[0]
  let high_c = if self.theme.palette.length() > 1 {
    self.theme.palette[1]
  } else {
    base_c
  }
  let peak_c = if self.theme.palette.length() > 2 {
    self.theme.palette[2]
  } else {
    high_c
  }

  for r in 0..<(self.rows - 1) {
    for c in 0..<(self.cols - 1) {
      let (x00, y00, z00) = project(r, c)
      let (x10, y10, z10) = project(r, c + 1)
      let (x11, y11, z11) = project(r + 1, c + 1)
      let (x01, y01, z01) = project(r + 1, c)
      let z_avg = (z00 + z10 + z11 + z01) * 0.25
      let stroke_col = if z_avg > 0.66 {
        peak_c
      } else if z_avg > 0.34 {
        high_c
      } else {
        base_c
      }
      let rgb = stroke_col.rgb8()
      let fill_col = @moonrgba.Color::rgb(
        rgb.0,
        rgb.1,
        rgb.2,
        alpha=0.14 + z_avg * 0.24,
      )
      draw.push(
        @surf.DrawCmd::Path(
          ops=[
            @surf.PathOp::MoveTo(x00, y00),
            @surf.PathOp::LineTo(x10, y10),
            @surf.PathOp::LineTo(x11, y11),
            @surf.PathOp::LineTo(x01, y01),
            @surf.PathOp::Close,
          ],
          fill=Some(@surf.Fill::Solid(fill_col)),
          stroke=Some(@surf.Stroke::new(stroke_col, width=1.15)),
        ),
      )
    }
  }

  let pass = @surf.Pass3D::new(
    "plot3d",
    box,
    clear_color=self.theme.background,
    scene_tag="moonplot/surface3d",
  )
  @surf.Frame::new(
    vp,
    background=self.theme.background,
    title=Some(self.title),
    draw~,
    passes_3d=[pass],
  )
}
