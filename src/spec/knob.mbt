// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Unified classified error type for `moonplot` operations.
#derive(Eq, Debug)
pub(all) suberror PlotError {
  /// Invalid JSON syntax or malformed Vega-Lite specification.
  InvalidJson(String)
  /// Required field is missing from the specification.
  MissingField(String)
  /// Provided parameter value is invalid or out of domain.
  InvalidValue(String)
  /// Safety limit exceeded (depth, point count, series count, or label count).
  LimitExceeded(String)
  /// Internal rendering or invariant failure.
  Internal(String)
}

///|
/// Classify a `PlotError` for `@moonward` backpressure and retry policies.
pub fn PlotError::error_class(self : PlotError) -> @moonward.ErrorClass {
  match self {
    InvalidJson(_) | MissingField(_) | InvalidValue(_) =>
      @moonward.ErrorClass::Refused
    LimitExceeded(_) => @moonward.ErrorClass::Exceeded
    Internal(_) => @moonward.ErrorClass::Broken
  }
}

///|
pub impl @moonward.ErrorClassified for PlotError with fn error_class(self) {
  self.error_class()
}

///|
/// Error raised when decoding a Vega-Lite JSON `PlotSpec`.
#derive(Eq, Debug)
pub(all) suberror SpecError {
  InvalidJson(String)
  MissingField(String)
  InvalidValue(String)
  LimitExceeded(String)
}

///|
/// Classify a `SpecError` for `@moonward` error handling.
pub fn SpecError::error_class(self : SpecError) -> @moonward.ErrorClass {
  match self {
    InvalidJson(_) | MissingField(_) | InvalidValue(_) =>
      @moonward.ErrorClass::Refused
    LimitExceeded(_) => @moonward.ErrorClass::Exceeded
  }
}

///|
pub impl @moonward.ErrorClassified for SpecError with fn error_class(self) {
  self.error_class()
}

///|
/// Four-state UI theme selection aligned with the MoonStack shell standard.
#derive(Eq, Debug)
pub(all) enum ThemeMode {
  /// Follow the host system colour preference.
  System
  /// Always use the light palette.
  Light
  /// Always use the dark palette.
  Dark
  /// Follow local wall-clock hour (`07:00–18:59` light, otherwise dark).
  Scheduled
}

///|
/// Typography and spacing preset for chart output.
#derive(Eq, Debug)
pub(all) enum LayoutPreset {
  /// Compact high-contrast layout suited for printed papers.
  Paper
  /// Large typography suited for slides and talks.
  Presentation
  /// Balanced layout suited for interactive dashboards.
  Dashboard
}

///|
/// Safety limits protecting JSON decoding and rendering from DoS payloads.
#derive(Eq, Debug)
pub(all) struct PlotLimits {
  /// Maximum number of data points allowed across a single series.
  max_points : Int32
  /// Maximum nesting depth allowed when decoding JSON specifications.
  max_json_depth : Int32
  /// Maximum number of series layers permitted in a single `PlotSpec`.
  max_series : Int32
  /// Maximum number of text labels processed by collision placement.
  max_labels : Int32
}

///|
/// Default generous safety limits for interactive and scientific charts.
pub fn PlotLimits::default() -> PlotLimits {
  { max_points: 100000, max_json_depth: 32, max_series: 256, max_labels: 2048, }
}

///|
/// Tight safety limits suitable for untrusted LLM-generated JSON specs.
pub fn PlotLimits::strict() -> PlotLimits {
  { max_points: 5000, max_json_depth: 12, max_series: 32, max_labels: 256, }
}

///|
pub impl @moonknob.Mergeable for PlotLimits with fn merge_into(
  self,
  extra,
  m,
  prefix,
) {
  let k = fn(name : String) -> String {
    @moonknob.Merge::scoped_name(prefix, name)
  }
  {
    max_points: m.pick(k("max_points"), self.max_points, Some(extra.max_points)),
    max_json_depth: m.pick(
      k("max_json_depth"),
      self.max_json_depth,
      Some(extra.max_json_depth),
    ),
    max_series: m.pick(k("max_series"), self.max_series, Some(extra.max_series)),
    max_labels: m.pick(k("max_labels"), self.max_labels, Some(extra.max_labels)),
  }
}

///|
/// Resolve `PlotLimits` using `@moonknob` three-layer merge (`Preset < Config < Flat`).
#callsite(autofill(loc))
pub fn PlotLimits::resolve(
  config? : PlotLimits,
  max_points? : Int32,
  max_json_depth? : Int32,
  max_series? : Int32,
  max_labels? : Int32,
  wins~ : @moonknob.Wins = @moonknob.Wins::Extra,
  loc~ : SourceLoc,
) -> PlotLimits {
  let base = PlotLimits::default()
  let m = @moonknob.Merge::new(wins)
  let with_cfg = match config {
    Some(c) => m.combine(base, c, prefix="limits")
    None => base
  }
  ignore(loc)
  {
    max_points: m.pick("limits.max_points", with_cfg.max_points, max_points),
    max_json_depth: m.pick(
      "limits.max_json_depth",
      with_cfg.max_json_depth,
      max_json_depth,
    ),
    max_series: m.pick("limits.max_series", with_cfg.max_series, max_series),
    max_labels: m.pick("limits.max_labels", with_cfg.max_labels, max_labels),
  }
}

///|
/// Three-layer configurable chart theme and layout options via `@moonknob`.
#derive(Eq, Debug)
pub(all) struct PlotThemeConfig {
  /// Four-state theme mode (`System`/`Light`/`Dark`/`Scheduled`).
  mode : ThemeMode
  /// Layout spacing and typography preset.
  preset : LayoutPreset
  /// Base axis and label font size in pixels.
  font_size : Double
  /// Left panel padding in pixels.
  pad_l : Double
  /// Right panel padding in pixels.
  pad_r : Double
  /// Top panel padding in pixels.
  pad_t : Double
  /// Bottom panel padding in pixels.
  pad_b : Double
  /// Default line stroke width in pixels.
  stroke_width : Double
  /// Default scatter point radius in pixels.
  point_radius : Double
  /// Whether background grid lines are drawn.
  show_grid : Bool
  /// Whether a legend is shown for multi-series plots.
  show_legend : Bool
}

///|
/// Build a `PlotThemeConfig` initialized from a `LayoutPreset`.
pub fn PlotThemeConfig::preset(
  preset : LayoutPreset,
  mode~ : ThemeMode = ThemeMode::System,
) -> PlotThemeConfig {
  match preset {
    Paper =>
      {
        mode,
        preset,
        font_size: 10.0,
        pad_l: 48.0,
        pad_r: 18.0,
        pad_t: 38.0,
        pad_b: 32.0,
        stroke_width: 1.5,
        point_radius: 3.0,
        show_grid: true,
        show_legend: true,
      }
    Presentation =>
      {
        mode,
        preset,
        font_size: 14.0,
        pad_l: 68.0,
        pad_r: 28.0,
        pad_t: 60.0,
        pad_b: 44.0,
        stroke_width: 3.0,
        point_radius: 5.5,
        show_grid: true,
        show_legend: true,
      }
    Dashboard =>
      {
        mode,
        preset,
        font_size: 11.0,
        pad_l: 56.0,
        pad_r: 22.0,
        pad_t: 52.0,
        pad_b: 36.0,
        stroke_width: 2.0,
        point_radius: 4.0,
        show_grid: true,
        show_legend: true,
      }
  }
}

///|
/// Default dashboard theme configuration.
pub fn PlotThemeConfig::default() -> PlotThemeConfig {
  PlotThemeConfig::preset(LayoutPreset::Dashboard)
}

///|
pub impl @moonknob.Mergeable for PlotThemeConfig with fn merge_into(
  self,
  extra,
  m,
  prefix,
) {
  let k = fn(name : String) -> String {
    @moonknob.Merge::scoped_name(prefix, name)
  }
  {
    mode: m.pick(k("mode"), self.mode, Some(extra.mode)),
    preset: m.pick(k("preset"), self.preset, Some(extra.preset)),
    font_size: m.pick(k("font_size"), self.font_size, Some(extra.font_size)),
    pad_l: m.pick(k("pad_l"), self.pad_l, Some(extra.pad_l)),
    pad_r: m.pick(k("pad_r"), self.pad_r, Some(extra.pad_r)),
    pad_t: m.pick(k("pad_t"), self.pad_t, Some(extra.pad_t)),
    pad_b: m.pick(k("pad_b"), self.pad_b, Some(extra.pad_b)),
    stroke_width: m.pick(
      k("stroke_width"),
      self.stroke_width,
      Some(extra.stroke_width),
    ),
    point_radius: m.pick(
      k("point_radius"),
      self.point_radius,
      Some(extra.point_radius),
    ),
    show_grid: m.pick(k("show_grid"), self.show_grid, Some(extra.show_grid)),
    show_legend: m.pick(
      k("show_legend"),
      self.show_legend,
      Some(extra.show_legend),
    ),
  }
}

///|
/// Resolve `PlotThemeConfig` via `@moonknob` three-layer merge (`Preset < Config < Flat`).
#callsite(autofill(loc))
pub fn PlotThemeConfig::resolve(
  preset~ : LayoutPreset = LayoutPreset::Dashboard,
  config? : PlotThemeConfig,
  mode? : ThemeMode,
  font_size? : Double,
  pad_l? : Double,
  pad_r? : Double,
  pad_t? : Double,
  pad_b? : Double,
  stroke_width? : Double,
  point_radius? : Double,
  show_grid? : Bool,
  show_legend? : Bool,
  wins~ : @moonknob.Wins = @moonknob.Wins::Extra,
  loc~ : SourceLoc,
) -> PlotThemeConfig {
  let base = PlotThemeConfig::preset(preset)
  let m = @moonknob.Merge::new(wins)
  let c = match config {
    Some(cfg) => m.combine(base, cfg, prefix="theme")
    None => base
  }
  ignore(loc)
  {
    mode: m.pick("theme.mode", c.mode, mode),
    preset: c.preset,
    font_size: m.pick("theme.font_size", c.font_size, font_size),
    pad_l: m.pick("theme.pad_l", c.pad_l, pad_l),
    pad_r: m.pick("theme.pad_r", c.pad_r, pad_r),
    pad_t: m.pick("theme.pad_t", c.pad_t, pad_t),
    pad_b: m.pick("theme.pad_b", c.pad_b, pad_b),
    stroke_width: m.pick("theme.stroke_width", c.stroke_width, stroke_width),
    point_radius: m.pick("theme.point_radius", c.point_radius, point_radius),
    show_grid: m.pick("theme.show_grid", c.show_grid, show_grid),
    show_legend: m.pick("theme.show_legend", c.show_legend, show_legend),
  }
}

///|
/// Materialise a concrete `PlotTheme` from this configuration.
pub fn PlotThemeConfig::to_theme(
  self : PlotThemeConfig,
  system_dark~ : Bool = true,
  hour~ : Int32 = 12,
) -> PlotTheme {
  let use_dark = match self.mode {
    Dark => true
    Light => false
    System => system_dark
    Scheduled => hour < 7 || hour >= 19
  }
  if use_dark {
    PlotTheme::dark()
  } else {
    PlotTheme::light()
  }
}
