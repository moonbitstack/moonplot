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
/// Compile a `Plot` into a backend-agnostic `moonsurf.Frame`.
pub fn frame(
  p : @grammar.Plot,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
) -> @surf.Frame {
  @render.render_frame(p.spec(), width~, height~)
}

///|
/// Render a `Plot` directly to WAI-ARIA accessible SVG.
pub fn svg(
  p : @grammar.Plot,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
) -> String {
  @render.to_svg(p.spec(), width~, height~)
}

///|
/// Render a multi-panel `ChartGrid` directly to WAI-ARIA accessible SVG.
pub fn grid_svg(
  grid : @grammar.ChartGrid,
  width~ : Double = 960.0,
  height~ : Double = 560.0,
) -> String {
  @render.grid_to_svg(grid, width~, height~)
}

///|
/// Render a `Plot` directly to ANSI terminal cells (Braille mode).
pub fn tty(p : @grammar.Plot, cols~ : Int32 = 80, rows~ : Int32 = 24) -> String {
  @render.to_tty(p.spec(), cols~, rows~)
}

///|
/// Render a `Plot` directly to dense Unicode `2x3` Sextant terminal blocks.
pub fn tty_sextant(
  p : @grammar.Plot,
  cols~ : Int32 = 60,
  rows~ : Int32 = 16,
) -> String {
  @render.to_tty_sextant(p.spec(), cols~, rows~)
}

///|
/// Export a `Plot` directly to a vector PDF 1.4 byte buffer.
pub fn pdf(
  p : @grammar.Plot,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
) -> Bytes {
  @render.to_pdf(p.spec(), width~, height~)
}

///|
/// Export a `Plot` directly to a standalone RGBA PNG byte buffer.
pub fn png(
  p : @grammar.Plot,
  width~ : Int32 = 320,
  height~ : Int32 = 200,
) -> Bytes {
  @render.to_png(p.spec(), width~, height~)
}

///|
/// Serialise a `Plot` to Vega-Lite v5 compatible JSON text.
pub fn to_json(p : @grammar.Plot) -> String {
  p.spec().to_json_string()
}

///|
/// Parse a Vega-Lite v5 compatible JSON string into a `@spec.PlotSpec`.
pub fn from_json(text : String) -> @spec.PlotSpec raise @spec.SpecError {
  @spec.PlotSpec::from_json_string(text)
}

///|
/// Parse a Vega-Lite v5 JSON string enforcing explicit `@spec.PlotLimits`.
pub fn from_json_with_limits(
  text : String,
  limits : @spec.PlotLimits,
) -> @spec.PlotSpec raise @spec.SpecError {
  @spec.PlotSpec::from_json_string_with_limits(text, limits)
}

///|
/// Hit-test a pointer position against a `Plot`'s rendered marks.
pub fn hit_test(
  p : @grammar.Plot,
  px : Double,
  py : Double,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
  max_radius~ : Double = 14.0,
) -> @interact.HitResult? {
  @interact.hit_test(p.spec(), px, py, width~, height~, max_radius~)
}

///|
/// Select all `(series_idx, point_idx)` points inside a screen brush rectangle.
pub fn brush_select(
  p : @grammar.Plot,
  px0 : Double,
  py0 : Double,
  px1 : Double,
  py1 : Double,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
) -> @interact.BrushBox {
  @interact.brush_select(p.spec(), px0, py0, px1, py1, width~, height~)
}

///|
/// Select all `(series_idx, point_idx)` points inside a freeform screen polygon lasso.
pub fn lasso_select(
  p : @grammar.Plot,
  polygon : Array[(Double, Double)],
  width~ : Double = 640.0,
  height~ : Double = 400.0,
) -> @interact.LassoSelection {
  @interact.lasso_select(p.spec(), polygon, width~, height~)
}

///|
/// Place collision-free text labels inside a viewport rectangle.
pub fn place_labels(
  anchors : Array[(Double, Double, String)],
  vp_x0~ : Double = 0.0,
  vp_y0~ : Double = 0.0,
  vp_x1~ : Double = 640.0,
  vp_y1~ : Double = 400.0,
  font_size~ : Double = 10.0,
) -> Array[@render.PlacedLabel] {
  @render.place_labels(anchors, vp_x0~, vp_y0~, vp_x1~, vp_y1~, font_size~)
}

///|
/// Compute a zoomed and panned data domain anchored at `(anchor_px, anchor_py)`.
pub fn zoom_pan(
  p : @grammar.Plot,
  zoom_factor~ : Double = 1.0,
  anchor_px? : Double,
  anchor_py? : Double,
  pan_dx_px~ : Double = 0.0,
  pan_dy_px~ : Double = 0.0,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
) -> @interact.ViewDomain {
  let layout = @interact.layout_of(p.spec(), width~, height~)
  @interact.zoom_pan(
    layout,
    zoom_factor~,
    anchor_px?,
    anchor_py?,
    pan_dx_px~,
    pan_dy_px~,
  )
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

///|
/// Construct a 3D point cloud plot.
pub fn point_cloud3d(
  xs : Array[Double],
  ys : Array[Double],
  zs : Array[Double],
  title~ : String = "Point Cloud 3D",
) -> @plot3d.PointCloud3D {
  @plot3d.PointCloud3D::new(xs, ys, zs, title~)
}

///|
/// Construct a 3D scalar volume isosurface.
pub fn isosurface3d(
  nx : Int32,
  ny : Int32,
  nz : Int32,
  values : Array[Double],
  level~ : Double = 0.0,
  title~ : String = "Isosurface 3D",
) -> @plot3d.Isosurface3D {
  @plot3d.Isosurface3D::new(nx, ny, nz, values, level~, title~)
}

///|
/// Construct a 3D discrete vector field.
pub fn vector_field3d(
  xs : Array[Double],
  ys : Array[Double],
  zs : Array[Double],
  u : Array[Double],
  v : Array[Double],
  w : Array[Double],
  title~ : String = "Vector Field 3D",
) -> @plot3d.VectorField3D {
  @plot3d.VectorField3D::new(xs, ys, zs, u, v, w, title~)
}

///|
/// Construct a 3D tubular trajectory.
pub fn trajectory3d(
  xs : Array[Double],
  ys : Array[Double],
  zs : Array[Double],
  radius~ : Double = 0.03,
  title~ : String = "Trajectory 3D",
) -> @plot3d.Trajectory3D {
  @plot3d.Trajectory3D::new(xs, ys, zs, radius~, title~)
}

///|
/// Build an OpenTelemetry span waterfall diagnostic chart specification.
pub fn span_waterfall(
  spans : Array[@diag.SpanRecord],
  title~ : String = "Trace Span Waterfall",
) -> @spec.PlotSpec {
  @diag.plot_span_waterfall(spans, title~)
}

///|
/// Compute interactive pick metadata for OpenTelemetry spans.
pub fn span_pick_meta(
  spans : Array[@diag.SpanRecord],
) -> Array[@diag.SpanPickMeta] {
  @diag.span_pick_meta(spans)
}

///|
/// Compute interactive pick metadata for parallel-coordinates rows.
pub fn parcoords_pick_meta(
  dim_names : Array[String],
  rows : Array[Array[Double]],
) -> Array[@diag.ParcoordsPickMeta] {
  @diag.parcoords_pick_meta(dim_names, rows)
}
