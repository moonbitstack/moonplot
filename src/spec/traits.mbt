// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Backend-agnostic primitive emitted by custom `MarkRenderer` implementations.
pub(all) enum MarkCmd {
  /// Line segment from `(x0, y0)` to `(x1, y1)` in screen pixels.
  Line(
    x0~ : Double,
    y0~ : Double,
    x1~ : Double,
    y1~ : Double,
    color~ : @moonrgba.Color,
    width~ : Double,
  )
  /// Filled or stroked circle in screen pixels.
  Circle(
    cx~ : Double,
    cy~ : Double,
    r~ : Double,
    fill~ : @moonrgba.Color,
    stroke~ : @moonrgba.Color?,
    width~ : Double,
  )
  /// Filled or stroked rectangle in screen pixels.
  Rect(
    x~ : Double,
    y~ : Double,
    w~ : Double,
    h~ : Double,
    fill~ : @moonrgba.Color,
    stroke~ : @moonrgba.Color?,
    width~ : Double,
  )
  /// Closed filled polygon with screen-space vertices.
  Polygon(
    points~ : Array[(Double, Double)],
    fill~ : @moonrgba.Color,
    stroke~ : @moonrgba.Color?,
    width~ : Double,
  )
  /// Text label anchored at `(x, y)` in screen pixels.
  Text(
    x~ : Double,
    y~ : Double,
    text~ : String,
    color~ : @moonrgba.Color,
    size~ : Double,
  )
}

///|
/// Projection context passed to a custom `MarkRenderer`.
pub(all) struct MarkContext {
  /// Left edge of the panel plotting region in pixels.
  pad_l : Double
  /// Top edge of the panel plotting region in pixels.
  pad_t : Double
  /// Width of the panel plotting region in pixels.
  plot_w : Double
  /// Height of the panel plotting region in pixels.
  plot_h : Double
  /// Data-space X lower bound.
  x0 : Double
  /// Data-space X upper bound.
  x1 : Double
  /// Data-space Y lower bound.
  y0 : Double
  /// Data-space Y upper bound.
  y1 : Double
  /// Active X axis scale.
  x_scale : Scale
  /// Active Y axis scale.
  y_scale : Scale
  /// Active plot theme.
  theme : PlotTheme
}

///|
/// Map a data-space point `(x, y)` into screen pixels inside this context.
pub fn MarkContext::project(
  self : MarkContext,
  x : Double,
  y : Double,
) -> (Double, Double) {
  let px = self.x_scale.map(
    x,
    self.x0,
    self.x1,
    self.pad_l,
    self.pad_l + self.plot_w,
  )
  let py = self.y_scale.map(
    y,
    self.y0,
    self.y1,
    self.pad_t + self.plot_h,
    self.pad_t,
  )
  (px, py)
}

///|
/// Open extension seam for custom chart geometry layers (OCP `P01`/`P03`).
///
/// Implement this trait in any downstream package to add domain-specific marks
/// (e.g. Smith charts, genomic tracks, Bode plots) without modifying `moonplot`.
pub(open) trait MarkRenderer {
  /// Stable identifier used for serialization and legend keys.
  fn mark_id(Self) -> String

  /// Emit backend-agnostic drawing primitives for the given series.
  fn render_mark(Self, Series, MarkContext, @moonrgba.Color) -> Array[MarkCmd]
}

///|
/// Open extension seam for custom statistical data transformations.
pub(open) trait StatTransform {
  /// Stable identifier describing this transform.
  fn stat_id(Self) -> String

  /// Transform raw `(xs, ys, labels)` columns into derived plotting columns.
  fn apply(Self, Array[Double], Array[Double], Array[String]) -> (
    Array[Double],
    Array[Double],
    Array[String],
  )
}

///|
/// Open extension seam for custom monotonic axis scale transformations.
pub(open) trait ScaleTransform {
  /// Stable identifier used for serialization and diagnostics.
  fn scale_id(Self) -> String

  /// Forward transform from data space into linearised space.
  fn transform(Self, Double) -> Double

  /// Inverse transform from linearised space back into data space.
  fn inverse_transform(Self, Double) -> Double
}
