// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Axis scale mode.
pub(all) enum Scale {
  Linear
  Log
  Ordinal
  Log10
  Symlog(Double)
  Sqrt
  Time
  Band(Array[String])
  /// Quantile mapping defined by sorted sample breakpoints.
  Quantile(Array[Double])
  /// Discrete threshold mapping defined by ascending boundary values.
  Threshold(Array[Double])
  /// User-defined open monotonic scale transform (`P01`/`P03`).
  Custom(&ScaleTransform)
}

///|
/// Structural equality check for built-in and custom `Scale` variants.
pub fn Scale::equal(self : Scale, other : Scale) -> Bool {
  match (self, other) {
    (Linear, Linear)
    | (Log, Log)
    | (Ordinal, Ordinal)
    | (Log10, Log10)
    | (Sqrt, Sqrt)
    | (Time, Time) => true
    (Symlog(a), Symlog(b)) => a == b
    (Band(a), Band(b)) => a == b
    (Quantile(a), Quantile(b)) | (Threshold(a), Threshold(b)) => a == b
    (Custom(a), Custom(b)) => a.scale_id() == b.scale_id()
    _ => false
  }
}

///|
pub impl Eq for Scale with fn equal(self, other) {
  self.equal(other)
}

///|
/// Human-readable identifier for a `Scale`.
pub fn Scale::name(self : Scale) -> String {
  match self {
    Linear => "linear"
    Log => "log"
    Ordinal => "ordinal"
    Log10 => "log10"
    Symlog(lt) => "symlog(\{lt})"
    Sqrt => "sqrt"
    Time => "time"
    Band(_) => "band"
    Quantile(_) => "quantile"
    Threshold(_) => "threshold"
    Custom(t) => "custom(\{t.scale_id()})"
  }
}

///|
pub impl Show for Scale with fn output(self, logger) {
  logger.write_string(self.name())
}

///|
pub impl @debug.Debug for Scale with fn to_repr(self) {
  @debug.Repr(self.name())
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
/// Supported 2D plot geometry types including open `Custom` extension seam.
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
  /// Half-violin + boxplot + deterministic jitter scatter.
  Raincloud
  /// Confidence error band alias rendered as a shaded ribbon.
  ErrorBand
  /// Financial OHLC candlestick mark.
  Candlestick
  /// Clustered heatmap paired with hierarchical dendrograms.
  Clustermap
  /// Multi-axis polar spider/radar polygon mark.
  Radar
  /// Layered flow Sankey diagram.
  Sankey
  /// Squarified rectangular treemap hierarchy mark.
  Treemap
  /// Radial multi-ring sunburst hierarchy mark.
  Sunburst
  /// User-defined mark renderer (`P01`/`P03`).
  Custom(&MarkRenderer)
}

///|
/// Structural equality check for built-in and custom `GeomKind` variants.
pub fn GeomKind::equal(self : GeomKind, other : GeomKind) -> Bool {
  match (self, other) {
    (Line, Line)
    | (Scatter, Scatter)
    | (Bar, Bar)
    | (Area, Area)
    | (Histogram, Histogram)
    | (Heatmap, Heatmap)
    | (BoxPlot, BoxPlot)
    | (Ribbon, Ribbon)
    | (ErrorBar, ErrorBar)
    | (Violin, Violin)
    | (Contour, Contour)
    | (Segment, Segment)
    | (Text, Text)
    | (Raincloud, Raincloud)
    | (ErrorBand, ErrorBand)
    | (Candlestick, Candlestick)
    | (Clustermap, Clustermap)
    | (Radar, Radar)
    | (Sankey, Sankey)
    | (Treemap, Treemap)
    | (Sunburst, Sunburst) => true
    (Custom(a), Custom(b)) => a.mark_id() == b.mark_id()
    _ => false
  }
}

///|
pub impl Eq for GeomKind with fn equal(self, other) {
  self.equal(other)
}

///|
/// Human-readable mark name for a `GeomKind`.
pub fn GeomKind::name(self : GeomKind) -> String {
  match self {
    Line => "line"
    Scatter => "point"
    Bar => "bar"
    Area => "area"
    Histogram => "hist"
    Heatmap => "rect"
    BoxPlot => "boxplot"
    Ribbon => "ribbon"
    ErrorBar => "errorbar"
    Violin => "violin"
    Contour => "contour"
    Segment => "rule"
    Text => "text"
    Raincloud => "raincloud"
    ErrorBand => "errorband"
    Candlestick => "candlestick"
    Clustermap => "clustermap"
    Radar => "radar"
    Sankey => "sankey"
    Treemap => "treemap"
    Sunburst => "sunburst"
    Custom(r) => "custom(\{r.mark_id()})"
  }
}

///|
pub impl Show for GeomKind with fn output(self, logger) {
  logger.write_string(self.name())
}

///|
pub impl @debug.Debug for GeomKind with fn to_repr(self) {
  @debug.Repr(self.name())
}

///|
/// A single plotted data series.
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
