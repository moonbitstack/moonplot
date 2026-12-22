// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Axis-sharing policy across faceted sub-panels.
#derive(Eq, Debug)
pub(all) enum FacetScales {
  Fixed
  FreeX
  FreeY
  Free
}

///|
/// Coordinate system transform mode.
#derive(Eq, Debug)
pub(all) enum CoordMode {
  Cartesian
  Flip
  Polar
}

///|
/// A single positioned panel inside a `ChartGrid`.
#derive(Debug)
pub(all) struct FacetPanel {
  title : String
  row : Int32
  col : Int32
  spec : @spec.PlotSpec
}

///|
/// Patchwork / facet multi-panel layout tree compiling into a single `moonsurf.Frame`.
#derive(Debug)
pub(all) struct ChartGrid {
  rows : Int32
  cols : Int32
  panels : Array[FacetPanel]
  title : String
  theme : @spec.PlotTheme
  shared_x : Bool
  shared_y : Bool
}

///|
/// Swap X and Y coordinates and labels on a `PlotSpec` (`coord_flip`).
pub fn coord_flip(spec : @spec.PlotSpec) -> @spec.PlotSpec {
  let flipped : Array[@spec.Series] = Array(capacity=spec.series.length())
  for s in spec.series {
    flipped.push({
      name: s.name,
      kind: s.kind,
      xs: s.ys.copy(),
      ys: s.xs.copy(),
      labels: s.labels.copy(),
      color: s.color,
      stroke_width: s.stroke_width,
      point_radius: s.point_radius,
    })
  }
  {
    title: spec.title,
    subtitle: spec.subtitle,
    x_label: spec.y_label,
    y_label: spec.x_label,
    x_scale: spec.y_scale,
    y_scale: spec.x_scale,
    theme: spec.theme,
    series: flipped,
  }
}

///|
/// Project a `PlotSpec` from `(angle, radius)` into Cartesian polar coordinates `(r cos theta, r sin theta)`.
pub fn coord_polar(spec : @spec.PlotSpec) -> @spec.PlotSpec {
  let out : Array[@spec.Series] = Array(capacity=spec.series.length())
  for s in spec.series {
    let n = if s.xs.length() < s.ys.length() {
      s.xs.length()
    } else {
      s.ys.length()
    }
    let mut x_lo = 0.0
    let mut x_hi = 1.0
    if n > 0 {
      x_lo = s.xs[0]
      x_hi = s.xs[0]
      for i in 0..<n {
        if s.xs[i] < x_lo {
          x_lo = s.xs[i]
        }
        if s.xs[i] > x_hi {
          x_hi = s.xs[i]
        }
      }
    }
    let span = if x_hi > x_lo { x_hi - x_lo } else { 1.0 }
    let pxs : Array[Double] = Array(capacity=n)
    let pys : Array[Double] = Array(capacity=n)
    for i in 0..<n {
      let theta = 2.0 * @math.PI * (s.xs[i] - x_lo) / span
      let r = s.ys[i]
      pxs.push(r * @math.cos(theta))
      pys.push(r * @math.sin(theta))
    }
    let next_kind = match s.kind {
      @spec.GeomKind::Bar => @spec.GeomKind::Area
      other => other
    }
    out.push({
      name: s.name,
      kind: next_kind,
      xs: pxs,
      ys: pys,
      labels: s.labels.copy(),
      color: s.color,
      stroke_width: s.stroke_width,
      point_radius: s.point_radius,
    })
  }
  {
    title: spec.title,
    subtitle: spec.subtitle,
    x_label: "",
    y_label: "",
    x_scale: @spec.Scale::Linear,
    y_scale: @spec.Scale::Linear,
    theme: spec.theme,
    series: out,
  }
}

///|
/// Flip X and Y axes on this builder's current layers.
pub fn Plot::coord_flip(self : Plot) -> Plot {
  let flipped = coord_flip(self.spec())
  let p = Plot::new(theme=flipped.theme)
  p.title_text = flipped.title
  p.subtitle_text = flipped.subtitle
  p.x_lbl = flipped.x_label
  p.y_lbl = flipped.y_label
  p.x_sc = flipped.x_scale
  p.y_sc = flipped.y_scale
  for s in flipped.series {
    p.items.push(s)
  }
  p
}

///|
/// Convert this builder's current layers into polar Cartesian coordinates.
pub fn Plot::coord_polar(self : Plot) -> Plot {
  let polar = coord_polar(self.spec())
  let p = Plot::new(theme=polar.theme)
  p.title_text = polar.title
  p.subtitle_text = polar.subtitle
  p.x_lbl = polar.x_label
  p.y_lbl = polar.y_label
  p.x_sc = polar.x_scale
  p.y_sc = polar.y_scale
  for s in polar.series {
    p.items.push(s)
  }
  p
}

///|
/// Wrap a single `PlotSpec` into a `1x1` `ChartGrid`.
pub fn ChartGrid::single(spec : @spec.PlotSpec) -> ChartGrid {
  {
    rows: 1,
    cols: 1,
    panels: [{ title: spec.title, row: 0, col: 0, spec, }],
    title: "",
    theme: spec.theme,
    shared_x: false,
    shared_y: false,
  }
}

///|
/// Compose two `ChartGrid`s horizontally (`left | right`).
pub fn ChartGrid::beside(self : ChartGrid, right : ChartGrid) -> ChartGrid {
  let rows = if self.rows > right.rows { self.rows } else { right.rows }
  let cols = self.cols + right.cols
  let panels : Array[FacetPanel] = Array(
    capacity=self.panels.length() + right.panels.length(),
  )
  for p in self.panels {
    panels.push(p)
  }
  for p in right.panels {
    panels.push({
      title: p.title,
      row: p.row,
      col: p.col + self.cols,
      spec: p.spec,
    })
  }
  {
    rows,
    cols,
    panels,
    title: if self.title.is_empty() {
      right.title
    } else {
      self.title
    },
    theme: self.theme,
    shared_x: false,
    shared_y: self.shared_y && right.shared_y,
  }
}

///|
/// Compose two `ChartGrid`s vertically (`top / bottom`).
pub fn ChartGrid::above(self : ChartGrid, bottom : ChartGrid) -> ChartGrid {
  let rows = self.rows + bottom.rows
  let cols = if self.cols > bottom.cols { self.cols } else { bottom.cols }
  let panels : Array[FacetPanel] = Array(
    capacity=self.panels.length() + bottom.panels.length(),
  )
  for p in self.panels {
    panels.push(p)
  }
  for p in bottom.panels {
    panels.push({
      title: p.title,
      row: p.row + self.rows,
      col: p.col,
      spec: p.spec,
    })
  }
  {
    rows,
    cols,
    panels,
    title: if self.title.is_empty() {
      bottom.title
    } else {
      self.title
    },
    theme: self.theme,
    shared_x: self.shared_x && bottom.shared_x,
    shared_y: false,
  }
}

///|
/// Arrange a flat list of `PlotSpec`s into a `rows x cols` grid.
pub fn ChartGrid::grid_layout(
  specs : Array[@spec.PlotSpec],
  cols~ : Int32 = 2,
  title~ : String = "",
  scales~ : FacetScales = FacetScales::Fixed,
) -> ChartGrid {
  let c = if cols < 1 { 1 } else { cols }
  let n = specs.length()
  let rows = if n == 0 { 1 } else { (n + c - 1) / c }
  let theme = if n > 0 { specs[0].theme } else { @spec.PlotTheme::dark() }
  let panels : Array[FacetPanel] = Array(capacity=n)
  for i in 0..<n {
    panels.push({
      title: specs[i].title,
      row: i / c,
      col: i % c,
      spec: specs[i],
    })
  }
  let shared_x = scales == FacetScales::Fixed || scales == FacetScales::FreeY
  let shared_y = scales == FacetScales::Fixed || scales == FacetScales::FreeX
  { rows, cols: c, panels, title, theme, shared_x, shared_y, }
}

///|
fn extract_series_subset(
  df : @col.DataFrame,
  indices : Array[Int32],
  x : String,
  y : String,
  kind : @spec.GeomKind,
  name : String,
) -> @spec.Series raise @col.Refused {
  let sx = df.column(x)
  let sy = df.column(y)
  let xs : Array[Double] = []
  let ys : Array[Double] = []
  let labels : Array[String] = []
  for i in indices {
    match scalar_num(sy.get(i)) {
      Some(yv) => {
        ys.push(yv)
        match scalar_num(sx.get(i)) {
          Some(xv) => xs.push(xv)
          None => {
            xs.push(xs.length().to_double())
            labels.push(sx.get(i).to_display())
          }
        }
      }
      None => ()
    }
  }
  {
    name,
    kind,
    xs,
    ys,
    labels,
    color: None,
    stroke_width: 2.0,
    point_radius: 4.0,
  }
}

///|
/// Split a `DataFrame` by a single categorical column into a wrapped small-multiples `ChartGrid`.
pub fn facet_wrap(
  df : @col.DataFrame,
  col~ : String,
  x~ : String,
  y~ : String,
  kind~ : @spec.GeomKind = @spec.GeomKind::Line,
  ncol? : Int32,
  scales~ : FacetScales = FacetScales::Fixed,
  title~ : String = "",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> ChartGrid raise @col.Refused {
  let fcol = df.column(col)
  let keys : Array[String] = []
  let buckets : Map[String, Array[Int32]] = Map([])
  for i in 0..<df.height() {
    let k = fcol.get(i).to_display()
    match buckets.get(k) {
      Some(arr) => arr.push(i)
      None => {
        keys.push(k)
        buckets.set(k, [i])
      }
    }
  }
  let cols = match ncol {
    Some(c) => if c < 1 { 1 } else { c }
    None =>
      if keys.length() <= 1 {
        1
      } else {
        let s = keys.length().to_double().sqrt().ceil().to_int()
        if s < 1 {
          1
        } else {
          s
        }
      }
  }
  let specs : Array[@spec.PlotSpec] = Array(capacity=keys.length())
  for k in keys {
    let rows_idx = buckets.get(k).unwrap()
    let ser = extract_series_subset(df, rows_idx, x, y, kind, k)
    specs.push({
      title: k,
      subtitle: "",
      x_label: x,
      y_label: y,
      x_scale: @spec.Scale::Linear,
      y_scale: @spec.Scale::Linear,
      theme,
      series: [ser],
    })
  }
  ChartGrid::grid_layout(specs, cols~, title~, scales~)
}

///|
/// Split a `DataFrame` by two categorical columns into a `rows x cols` facet matrix.
pub fn facet_grid(
  df : @col.DataFrame,
  rows~ : String,
  cols~ : String,
  x~ : String,
  y~ : String,
  kind~ : @spec.GeomKind = @spec.GeomKind::Line,
  scales~ : FacetScales = FacetScales::Fixed,
  title~ : String = "",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> ChartGrid raise @col.Refused {
  let rcol = df.column(rows)
  let ccol = df.column(cols)
  let r_keys : Array[String] = []
  let c_keys : Array[String] = []
  let r_seen : Map[String, Int32] = Map([])
  let c_seen : Map[String, Int32] = Map([])
  for i in 0..<df.height() {
    let rk = rcol.get(i).to_display()
    let ck = ccol.get(i).to_display()
    if !r_seen.contains(rk) {
      r_seen.set(rk, r_keys.length())
      r_keys.push(rk)
    }
    if !c_seen.contains(ck) {
      c_seen.set(ck, c_keys.length())
      c_keys.push(ck)
    }
  }
  let n_rows = if r_keys.is_empty() { 1 } else { r_keys.length() }
  let n_cols = if c_keys.is_empty() { 1 } else { c_keys.length() }
  let cell_idx : Array[Array[Int32]] = Array::makei(n_rows * n_cols, fn(_) {
    []
  })
  for i in 0..<df.height() {
    let ri = r_seen.get(rcol.get(i).to_display()).unwrap()
    let ci = c_seen.get(ccol.get(i).to_display()).unwrap()
    cell_idx[ri * n_cols + ci].push(i)
  }
  let panels : Array[FacetPanel] = []
  for ri in 0..<r_keys.length() {
    for ci in 0..<c_keys.length() {
      let label = "\{r_keys[ri]} | \{c_keys[ci]}"
      let ser = extract_series_subset(
        df,
        cell_idx[ri * n_cols + ci],
        x,
        y,
        kind,
        label,
      )
      panels.push({
        title: label,
        row: ri,
        col: ci,
        spec: {
          title: label,
          subtitle: "",
          x_label: x,
          y_label: y,
          x_scale: @spec.Scale::Linear,
          y_scale: @spec.Scale::Linear,
          theme,
          series: [ser],
        },
      })
    }
  }
  let shared_x = scales == FacetScales::Fixed || scales == FacetScales::FreeY
  let shared_y = scales == FacetScales::Fixed || scales == FacetScales::FreeX
  { rows: n_rows, cols: n_cols, panels, title, theme, shared_x, shared_y, }
}
