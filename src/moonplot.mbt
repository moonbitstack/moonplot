// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Create a fluent `Plot` builder.
pub fn plot(
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> @grammar.Plot {
  @grammar.Plot::new(theme~)
}

///|
/// Render a `Plot` directly to SVG.
pub fn svg(
  p : @grammar.Plot,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
) -> String {
  @render.to_svg(p.spec(), width~, height~)
}

///|
/// Render a `Plot` directly to ANSI terminal cells.
pub fn tty(p : @grammar.Plot, cols~ : Int32 = 80, rows~ : Int32 = 24) -> String {
  @render.to_tty(p.spec(), cols~, rows~)
}

///|
/// Construct a 3D surface plot.
pub fn surface3d(
  rows : Int32,
  cols : Int32,
  heights : Array[Double],
  title~ : String = "Surface 3D",
) -> @plot3d.Surface3D {
  @plot3d.Surface3D::new(rows, cols, heights, title~)
}
