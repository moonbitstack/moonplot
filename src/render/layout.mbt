// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn rect_xywh(x : Double, y : Double, w : Double, h : Double) -> @moonmath.Rect {
  @moonmath.Rect::new(
    @moonmath.Vec2::new(Float::from_double(x), Float::from_double(y)),
    @moonmath.Vec2::new(Float::from_double(w), Float::from_double(h)),
  )
}

///|
fn parse_cell_label(raw : String) -> (Double, String) {
  let parts = raw.split("|").to_array()
  let num_s = if parts.length() > 0 { parts[0].to_owned() } else { "0" }
  let val = match
    (@moonjson.loads(num_s, flavor=@moonjson.strict) catch {
      _ => Json::number(0.0)
    }) {
    Number(n, ..) => n
    _ => 0.0
  }
  let text = if parts.length() > 1 {
    parts[1].to_owned()
  } else {
    let r = val.round()
    if (val - r).abs() < 1.0e-9 {
      "\{r.to_int64()}"
    } else {
      "\{(val * 100.0).round() / 100.0}"
    }
  }
  (val, text)
}

///|
fn data_bounds(spec : @spec.PlotSpec) -> (Double, Double, Double, Double, Bool) {
  let mut min_x = 0.0
  let mut max_x = 1.0
  let mut min_y = 0.0
  let mut max_y = 1.0
  let mut has_x = false
  let mut has_y = false
  let mut has_bars = false
  let mut has_heatmap = false
  let mut has_radar = false
  let mut has_hier = false
  for s in spec.series {
    match s.kind {
      @spec.GeomKind::Treemap | @spec.GeomKind::Sankey => {
        has_hier = true
        continue
      }
      @spec.GeomKind::Radar => has_radar = true
      _ => ()
    }
    for x in s.xs {
      if !has_x {
        min_x = x
        max_x = x
        has_x = true
      } else {
        if x < min_x {
          min_x = x
        }
        if x > max_x {
          max_x = x
        }
      }
    }
    for y in s.ys {
      if !has_y {
        min_y = y
        max_y = y
        has_y = true
      } else {
        if y < min_y {
          min_y = y
        }
        if y > max_y {
          max_y = y
        }
      }
    }
    match s.kind {
      @spec.GeomKind::Bar
      | @spec.GeomKind::Histogram
      | @spec.GeomKind::Candlestick => {
        has_bars = true
        if s.kind != @spec.GeomKind::Candlestick && min_y > 0.0 {
          min_y = 0.0
        }
      }
      @spec.GeomKind::Heatmap | @spec.GeomKind::Clustermap => has_heatmap = true
      _ => ()
    }
  }
  if has_hier && !has_x {
    return (0.0, 1.0, 0.0, 1.0, false)
  }
  if has_radar {
    return (-1.15, 1.15, -1.15, 1.15, false)
  }
  if has_bars {
    min_x = min_x - 0.65
    max_x = max_x + 0.65
    max_y = if max_y > 0.0 { max_y * 1.1 } else { 1.0 }
  }
  if has_heatmap {
    min_x = min_x - 0.5
    max_x = max_x + 0.5
    min_y = min_y - 0.5
    max_y = max_y + 0.5
  }
  if max_x == min_x {
    max_x = min_x + 1.0
  }
  if max_y == min_y {
    max_y = min_y + 1.0
  }
  (min_x, max_x, min_y, max_y, has_bars)
}

///|
fn compute_shared_bounds(
  grid : @grammar.ChartGrid,
) -> ((Double, Double)?, (Double, Double)?) {
  let mut shared_x : (Double, Double)? = None
  let mut shared_y : (Double, Double)? = None
  if (grid.shared_x || grid.shared_y) && !grid.panels.is_empty() {
    let mut gx0 = 0.0
    let mut gx1 = 1.0
    let mut gy0 = 0.0
    let mut gy1 = 1.0
    for i in 0..<grid.panels.length() {
      let (px0, px1, py0, py1, _) = data_bounds(grid.panels[i].spec)
      if i == 0 {
        gx0 = px0
        gx1 = px1
        gy0 = py0
        gy1 = py1
      } else {
        if px0 < gx0 {
          gx0 = px0
        }
        if px1 > gx1 {
          gx1 = px1
        }
        if py0 < gy0 {
          gy0 = py0
        }
        if py1 > gy1 {
          gy1 = py1
        }
      }
    }
    if grid.shared_x {
      shared_x = Some((gx0, gx1))
    }
    if grid.shared_y {
      shared_y = Some((gy0, gy1))
    }
  }
  (shared_x, shared_y)
}

///|
fn draw_legend(
  draw : Array[@surf.DrawCmd],
  plot : @spec.PlotSpec,
  px_l : Double,
  pw : Double,
  oy : Double,
) -> Unit {
  let th = plot.theme
  let items : Array[(String, @moonrgba.Color)] = []
  for i in 0..<plot.series.length() {
    let s = plot.series[i]
    if !s.ys.is_empty() && s.name != "Axis" && !s.name.is_empty() {
      let c = match s.color {
        Some(cc) => cc
        None => th.palette[i % th.palette.length()]
      }
      items.push((s.name, c))
    }
  }
  if items.length() > 1 && items.length() <= 6 && !plot.title.is_empty() {
    let mut lx = px_l + pw - 8.0
    let ly = oy + 20.0
    for i = items.length() - 1; i >= 0; i = i - 1 {
      let (name, col) = items[i]
      let est_w = name.length().to_double() * 6.0 + 18.0
      if lx - est_w < px_l + 180.0 {
        break
      }
      draw.push(
        @surf.DrawCmd::TextRun(
          x=lx,
          y=ly + 3.0,
          text=name,
          size=9.0,
          font="sans-serif",
          color=th.axis,
          align=@surf.Align::End,
        ),
      )
      draw.push(
        @surf.DrawCmd::Circle(
          cx=lx - name.length().to_double() * 5.8 - 6.0,
          cy=ly,
          r=3.5,
          fill=Some(@surf.Fill::Solid(col)),
          stroke=None,
        ),
      )
      lx = lx - est_w - 8.0
    }
  }
}
