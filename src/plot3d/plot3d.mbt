// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// 3D surface grid rendered via `moonsurf.Pass3D` plus isometric 2D wireframe fallback.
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
/// Render the 3D surface to a `moonsurf.Frame` containing a `Pass3D` slot and 2D isometric fallback.
pub fn Surface3D::to_frame(
  self : Surface3D,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
) -> @surf.Frame {
  let vp = @surf.Viewport::new(width, height)
  let box = @moonmath.Rect::new(
    @moonmath.Vec2::new(Float::from_double(24.0), Float::from_double(24.0)),
    @moonmath.Vec2::new(
      Float::from_double(width - 24.0),
      Float::from_double(height - 24.0),
    ),
  )
  let draw : Array[@surf.DrawCmd] = []
  let cx = width * 0.5
  let cy = height * 0.58
  let step = 18.0
  let accent = self.theme.palette[0]
  for r in 0..<self.rows {
    let ops : Array[@surf.PathOp] = []
    for c in 0..<self.cols {
      let idx = r * self.cols + c
      let z = if idx < self.heights.length() { self.heights[idx] } else { 0.0 }
      let sx = cx + (c.to_double() - r.to_double()) * step
      let sy = cy + (c.to_double() + r.to_double()) * step * 0.45 - z * 24.0
      if c == 0 {
        ops.push(@surf.PathOp::MoveTo(sx, sy))
      } else {
        ops.push(@surf.PathOp::LineTo(sx, sy))
      }
    }
    if ops.length() > 1 {
      draw.push(
        @surf.DrawCmd::Path(
          ops~,
          fill=None,
          stroke=Some(@surf.Stroke::new(accent, width=1.2)),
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
