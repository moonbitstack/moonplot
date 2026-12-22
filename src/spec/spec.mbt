// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Axis scale mode.
#derive(Eq, Debug)
pub(all) enum Scale {
  Linear
  Log
  Ordinal
  Log10
  Symlog(Double)
  Sqrt
  Time
  Band(Array[String])
}

///|
/// Visual theme tokens for charts.
#derive(Debug)
pub(all) struct PlotTheme {
  background : @moonrgba.Color
  panel : @moonrgba.Color
  grid : @moonrgba.Color
  axis : @moonrgba.Color
  text : @moonrgba.Color
  palette : Array[@moonrgba.Color]
}

///|
/// Light chart theme.
pub fn PlotTheme::light() -> PlotTheme {
  {
    background: @moonrgba.Color::rgb(250, 250, 252),
    panel: @moonrgba.Color::rgb(255, 255, 255),
    grid: @moonrgba.Color::rgb(226, 232, 240),
    axis: @moonrgba.Color::rgb(71, 85, 105),
    text: @moonrgba.Color::rgb(15, 23, 42),
    palette: [
      @moonrgba.Color::rgb(37, 99, 235),
      @moonrgba.Color::rgb(217, 119, 6),
      @moonrgba.Color::rgb(16, 185, 129),
      @moonrgba.Color::rgb(225, 29, 72),
      @moonrgba.Color::rgb(124, 58, 237),
      @moonrgba.Color::rgb(14, 165, 233),
    ],
  }
}

///|
/// Dark chart theme.
pub fn PlotTheme::dark() -> PlotTheme {
  {
    background: @moonrgba.Color::rgb(15, 17, 23),
    panel: @moonrgba.Color::rgb(22, 26, 35),
    grid: @moonrgba.Color::rgb(45, 55, 72),
    axis: @moonrgba.Color::rgb(148, 163, 184),
    text: @moonrgba.Color::rgb(241, 245, 249),
    palette: [
      @moonrgba.Color::rgb(96, 165, 250),
      @moonrgba.Color::rgb(251, 191, 36),
      @moonrgba.Color::rgb(52, 211, 153),
      @moonrgba.Color::rgb(251, 113, 133),
      @moonrgba.Color::rgb(167, 139, 250),
      @moonrgba.Color::rgb(56, 189, 248),
    ],
  }
}

///|
/// Supported 2D plot geometry types.
#derive(Eq, Debug)
pub(all) enum GeomKind {
  Line
  Scatter
  Bar
  Area
  Histogram
  Heatmap
  BoxPlot
  Ribbon
  ErrorBar
  Violin
  Contour
  Segment
  Text
}

///|
/// A single plotted data series.
#derive(Debug)
pub(all) struct Series {
  name : String
  kind : GeomKind
  xs : Array[Double]
  ys : Array[Double]
  labels : Array[String]
  color : @moonrgba.Color?
  stroke_width : Double
  point_radius : Double
}

///|
/// Complete 2D plot specification.
#derive(Debug)
pub(all) struct PlotSpec {
  title : String
  subtitle : String
  x_label : String
  y_label : String
  x_scale : Scale
  y_scale : Scale
  theme : PlotTheme
  series : Array[Series]
}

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
