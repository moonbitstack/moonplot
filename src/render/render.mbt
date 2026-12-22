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
  let val = match (@json.parse(num_s) catch { _ => Json::number(0.0) }) {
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
  for s in spec.series {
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
      @spec.GeomKind::Bar | @spec.GeomKind::Histogram => {
        has_bars = true
        if min_y > 0.0 {
          min_y = 0.0
        }
      }
      @spec.GeomKind::Heatmap => has_heatmap = true
      _ => ()
    }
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
fn draw_panel_into(
  draw : Array[@surf.DrawCmd],
  plot : @spec.PlotSpec,
  ox : Double,
  oy : Double,
  width : Double,
  height : Double,
  forced_x : (Double, Double)?,
  forced_y : (Double, Double)?,
) -> @moonmath.Rect {
  let th = plot.theme
  let pad_l = 56.0
  let pad_r = 22.0
  let pad_t = if plot.title.is_empty() { 20.0 } else { 52.0 }
  let pad_b = 36.0
  let pw = if width - pad_l - pad_r > 40.0 {
    width - pad_l - pad_r
  } else {
    40.0
  }
  let ph = if height - pad_t - pad_b > 40.0 {
    height - pad_t - pad_b
  } else {
    40.0
  }
  let px_l = ox + pad_l
  let py_t = oy + pad_t
  let plot_rect = rect_xywh(px_l, py_t, pw, ph)
  draw.push(
    @surf.DrawCmd::Rect(
      rect=plot_rect,
      radius=0.0,
      fill=Some(@surf.Fill::Solid(th.panel)),
      stroke=Some(@surf.Stroke::new(th.grid, width=1.0)),
    ),
  )
  if !plot.title.is_empty() {
    draw.push(
      @surf.DrawCmd::TextRun(
        x=px_l,
        y=oy + 22.0,
        text=plot.title,
        size=14.5,
        font="sans-serif",
        color=th.text,
        align=@surf.Align::Start,
      ),
    )
  }
  if !plot.subtitle.is_empty() {
    draw.push(
      @surf.DrawCmd::TextRun(
        x=px_l,
        y=oy + 39.0,
        text=plot.subtitle,
        size=10.5,
        font="monospace",
        color=th.axis,
        align=@surf.Align::Start,
      ),
    )
  }
  let (bx0, bx1, by0, by1, has_bars) = data_bounds(plot)
  let (x0, x1) = match forced_x {
    Some(pair) => pair
    None => (bx0, bx1)
  }
  let (y0, y1) = match forced_y {
    Some(pair) => pair
    None => (by0, by1)
  }
  let x_ticks = plot.x_scale.ticks(x0, x1, count=5)
  let y_ticks = plot.y_scale.ticks(y0, y1, count=5)
  let map_x = fn(x : Double) { plot.x_scale.map(x, x0, x1, px_l, px_l + pw) }
  let map_y = fn(y : Double) { plot.y_scale.map(y, y0, y1, py_t + ph, py_t) }
  for yt in y_ticks {
    let py = map_y(yt)
    if py >= py_t - 0.5 && py <= py_t + ph + 0.5 {
      draw.push(
        @surf.DrawCmd::Path(
          ops=[
            @surf.PathOp::MoveTo(px_l, py),
            @surf.PathOp::LineTo(px_l + pw, py),
          ],
          fill=None,
          stroke=Some(@surf.Stroke::new(th.grid, width=1.0)),
        ),
      )
      draw.push(
        @surf.DrawCmd::TextRun(
          x=px_l - 8.0,
          y=py + 3.5,
          text=plot.y_scale.format_tick(yt),
          size=9.5,
          font="monospace",
          color=th.axis,
          align=@surf.Align::End,
        ),
      )
    }
  }
  let mut has_cat_labels = false
  for s in plot.series {
    match s.kind {
      @spec.GeomKind::Heatmap
      | @spec.GeomKind::Text
      | @spec.GeomKind::Contour => continue
      @spec.GeomKind::BoxPlot =>
        if !s.labels.is_empty() && s.ys.length() >= s.labels.length() * 5 {
          has_cat_labels = true
          for i in 0..<s.labels.length() {
            let px = map_x(s.xs[i * 5])
            if px >= px_l && px <= px_l + pw {
              draw.push(
                @surf.DrawCmd::TextRun(
                  x=px,
                  y=py_t + ph + 16.0,
                  text=s.labels[i],
                  size=9.5,
                  font="monospace",
                  color=th.axis,
                  align=@surf.Align::Center,
                ),
              )
            }
          }
          break
        }
      _ =>
        if !s.labels.is_empty() {
          has_cat_labels = true
          let n = if s.xs.length() < s.labels.length() {
            s.xs.length()
          } else {
            s.labels.length()
          }
          for i in 0..<n {
            let px = map_x(s.xs[i])
            if px >= px_l && px <= px_l + pw {
              draw.push(
                @surf.DrawCmd::TextRun(
                  x=px,
                  y=py_t + ph + 16.0,
                  text=s.labels[i],
                  size=9.5,
                  font="monospace",
                  color=th.axis,
                  align=@surf.Align::Center,
                ),
              )
            }
          }
          break
        }
    }
  }
  if !has_cat_labels && !has_bars {
    for xt in x_ticks {
      let px = map_x(xt)
      if px >= px_l - 0.5 && px <= px_l + pw + 0.5 {
        draw.push(
          @surf.DrawCmd::Path(
            ops=[
              @surf.PathOp::MoveTo(px, py_t),
              @surf.PathOp::LineTo(px, py_t + ph),
            ],
            fill=None,
            stroke=Some(@surf.Stroke::new(th.grid, width=1.0)),
          ),
        )
        draw.push(
          @surf.DrawCmd::TextRun(
            x=px,
            y=py_t + ph + 16.0,
            text=plot.x_scale.format_tick(xt),
            size=9.5,
            font="monospace",
            color=th.axis,
            align=@surf.Align::Center,
          ),
        )
      }
    }
  }
  if !plot.x_label.is_empty() {
    draw.push(
      @surf.DrawCmd::TextRun(
        x=px_l + pw * 0.5,
        y=oy + height - 6.0,
        text=plot.x_label,
        size=10.0,
        font="sans-serif",
        color=th.axis,
        align=@surf.Align::Center,
      ),
    )
  }
  if !plot.y_label.is_empty() {
    draw.push(
      @surf.DrawCmd::TextRun(
        x=ox + 8.0,
        y=py_t + 12.0,
        text=plot.y_label,
        size=9.5,
        font="sans-serif",
        color=th.axis,
        align=@surf.Align::Start,
      ),
    )
  }
  draw.push(@surf.DrawCmd::PushClip(plot_rect))
  let mut idx = 0
  for s in plot.series {
    let col = match s.color {
      Some(c) => c
      None => th.palette[idx % th.palette.length()]
    }
    let count = if s.xs.length() < s.ys.length() {
      s.xs.length()
    } else {
      s.ys.length()
    }
    match s.kind {
      @spec.GeomKind::Line | @spec.GeomKind::Area =>
        if count > 0 {
          let ops : Array[@surf.PathOp] = []
          for i in 0..<count {
            let px = map_x(s.xs[i])
            let py = map_y(s.ys[i])
            if i == 0 {
              ops.push(@surf.PathOp::MoveTo(px, py))
            } else {
              ops.push(@surf.PathOp::LineTo(px, py))
            }
          }
          if s.kind == @spec.GeomKind::Area {
            let base_y = map_y(y0)
            ops.push(@surf.PathOp::LineTo(map_x(s.xs[count - 1]), base_y))
            ops.push(@surf.PathOp::LineTo(map_x(s.xs[0]), base_y))
            ops.push(@surf.PathOp::Close)
            let (r, g, b) = col.rgb8()
            let fill_col = @moonrgba.Color::rgb(r, g, b, alpha=0.2)
            draw.push(
              @surf.DrawCmd::Path(
                ops~,
                fill=Some(@surf.Fill::Solid(fill_col)),
                stroke=Some(@surf.Stroke::new(col, width=s.stroke_width)),
              ),
            )
          } else {
            draw.push(
              @surf.DrawCmd::Path(
                ops~,
                fill=None,
                stroke=Some(@surf.Stroke::new(col, width=s.stroke_width)),
              ),
            )
          }
        }
      @spec.GeomKind::Ribbon | @spec.GeomKind::Violin =>
        if count > 1 {
          let ops : Array[@surf.PathOp] = []
          for i in 0..<count {
            let px = map_x(s.xs[i])
            let py = map_y(s.ys[i])
            if i == 0 {
              ops.push(@surf.PathOp::MoveTo(px, py))
            } else {
              ops.push(@surf.PathOp::LineTo(px, py))
            }
          }
          ops.push(@surf.PathOp::Close)
          let (r, g, b) = col.rgb8()
          let fill_a = if s.kind == @spec.GeomKind::Violin {
            0.35
          } else {
            col.alpha
          }
          let fill_col = @moonrgba.Color::rgb(r, g, b, alpha=fill_a)
          let stroke_opt = if s.kind == @spec.GeomKind::Violin {
            Some(@surf.Stroke::new(col, width=s.stroke_width))
          } else {
            None
          }
          draw.push(
            @surf.DrawCmd::Path(
              ops~,
              fill=Some(@surf.Fill::Solid(fill_col)),
              stroke=stroke_opt,
            ),
          )
        }
      @spec.GeomKind::Scatter =>
        for i in 0..<count {
          draw.push(
            @surf.DrawCmd::Circle(
              cx=map_x(s.xs[i]),
              cy=map_y(s.ys[i]),
              r=if s.point_radius > 0.0 { s.point_radius } else { 4.0 },
              fill=Some(@surf.Fill::Solid(col)),
              stroke=None,
            ),
          )
        }
      @spec.GeomKind::Segment | @spec.GeomKind::Contour => {
        let mut i = 0
        while i + 1 < count {
          draw.push(
            @surf.DrawCmd::Path(
              ops=[
                @surf.PathOp::MoveTo(map_x(s.xs[i]), map_y(s.ys[i])),
                @surf.PathOp::LineTo(map_x(s.xs[i + 1]), map_y(s.ys[i + 1])),
              ],
              fill=None,
              stroke=Some(@surf.Stroke::new(col, width=s.stroke_width)),
            ),
          )
          i = i + 2
        }
      }
      @spec.GeomKind::ErrorBar => {
        let cap = 5.0
        let mut i = 0
        while i + 2 < count {
          let px = map_x(s.xs[i])
          let py_lo = map_y(s.ys[i])
          let py_mid = map_y(s.ys[i + 1])
          let py_hi = map_y(s.ys[i + 2])
          draw.push(
            @surf.DrawCmd::Path(
              ops=[
                @surf.PathOp::MoveTo(px, py_lo),
                @surf.PathOp::LineTo(px, py_hi),
                @surf.PathOp::MoveTo(px - cap, py_lo),
                @surf.PathOp::LineTo(px + cap, py_lo),
                @surf.PathOp::MoveTo(px - cap, py_hi),
                @surf.PathOp::LineTo(px + cap, py_hi),
              ],
              fill=None,
              stroke=Some(@surf.Stroke::new(col, width=s.stroke_width)),
            ),
          )
          draw.push(
            @surf.DrawCmd::Circle(
              cx=px,
              cy=py_mid,
              r=if s.point_radius > 0.0 { s.point_radius } else { 3.0 },
              fill=Some(@surf.Fill::Solid(col)),
              stroke=None,
            ),
          )
          i = i + 3
        }
      }
      @spec.GeomKind::Text => {
        let n = if count < s.labels.length() {
          count
        } else {
          s.labels.length()
        }
        let sz = if s.point_radius > 4.0 { s.point_radius } else { 10.0 }
        for i in 0..<n {
          draw.push(
            @surf.DrawCmd::TextRun(
              x=map_x(s.xs[i]) + 4.0,
              y=map_y(s.ys[i]) + 3.0,
              text=s.labels[i],
              size=sz,
              font="sans-serif",
              color=col,
              align=@surf.Align::Start,
            ),
          )
        }
      }
      @spec.GeomKind::Heatmap => {
        let pal = @spec.ColorPalette::Viridis
        let mut vmin = 0.0
        let mut vmax = 1.0
        let vals : Array[Double] = Array(capacity=count)
        let texts : Array[String] = Array(capacity=count)
        for i in 0..<count {
          let raw = if i < s.labels.length() { s.labels[i] } else { "0" }
          let (v, t) = parse_cell_label(raw)
          vals.push(v)
          texts.push(t)
          if i == 0 {
            vmin = v
            vmax = v
          } else {
            if v < vmin {
              vmin = v
            }
            if v > vmax {
              vmax = v
            }
          }
        }
        let vspan = if vmax > vmin { vmax - vmin } else { 1.0 }
        let cols_n = (x1 - x0).max(1.0)
        let rows_n = (y1 - y0).max(1.0)
        let cw = pw / cols_n
        let ch = ph / rows_n
        for i in 0..<count {
          let cx = map_x(s.xs[i])
          let cy = map_y(s.ys[i])
          let norm = (vals[i] - vmin) / vspan
          let fill_c = pal.sample(norm)
          draw.push(
            @surf.DrawCmd::Rect(
              rect=rect_xywh(cx - cw * 0.5, cy - ch * 0.5, cw, ch),
              radius=0.0,
              fill=Some(@surf.Fill::Solid(fill_c)),
              stroke=Some(@surf.Stroke::new(th.panel, width=1.0)),
            ),
          )
          if count <= 64 {
            let ink = if norm > 0.55 {
              @moonrgba.Color::rgb(15, 23, 42)
            } else {
              @moonrgba.Color::rgb(248, 250, 252)
            }
            draw.push(
              @surf.DrawCmd::TextRun(
                x=cx,
                y=cy + 3.5,
                text=texts[i],
                size=10.0,
                font="monospace",
                color=ink,
                align=@surf.Align::Center,
              ),
            )
          }
        }
      }
      @spec.GeomKind::BoxPlot =>
        if count >= 5 && count % 5 == 0 {
          let n_grp = count / 5
          let bw = if n_grp > 1 {
            pw / (n_grp.to_double() + 1.0) * 0.48
          } else {
            36.0
          }
          let (r, g, b) = col.rgb8()
          let fill_c = @moonrgba.Color::rgb(r, g, b, alpha=0.25)
          for gi in 0..<n_grp {
            let base = gi * 5
            let cx = map_x(s.xs[base])
            let w_lo = map_y(s.ys[base])
            let q1 = map_y(s.ys[base + 1])
            let med = map_y(s.ys[base + 2])
            let q3 = map_y(s.ys[base + 3])
            let w_hi = map_y(s.ys[base + 4])
            let top = if q3 < q1 { q3 } else { q1 }
            let h = (q1 - q3).abs().max(1.0)
            draw.push(
              @surf.DrawCmd::Path(
                ops=[
                  @surf.PathOp::MoveTo(cx, w_lo),
                  @surf.PathOp::LineTo(cx, w_hi),
                  @surf.PathOp::MoveTo(cx - bw * 0.25, w_lo),
                  @surf.PathOp::LineTo(cx + bw * 0.25, w_lo),
                  @surf.PathOp::MoveTo(cx - bw * 0.25, w_hi),
                  @surf.PathOp::LineTo(cx + bw * 0.25, w_hi),
                ],
                fill=None,
                stroke=Some(@surf.Stroke::new(col, width=1.4)),
              ),
            )
            draw.push(
              @surf.DrawCmd::Rect(
                rect=rect_xywh(cx - bw * 0.5, top, bw, h),
                radius=0.0,
                fill=Some(@surf.Fill::Solid(fill_c)),
                stroke=Some(@surf.Stroke::new(col, width=1.5)),
              ),
            )
            draw.push(
              @surf.DrawCmd::Path(
                ops=[
                  @surf.PathOp::MoveTo(cx - bw * 0.5, med),
                  @surf.PathOp::LineTo(cx + bw * 0.5, med),
                ],
                fill=None,
                stroke=Some(@surf.Stroke::new(col, width=2.2)),
              ),
            )
          }
        } else {
          let bw = if count > 1 {
            pw / (count.to_double() + 1.3) * 0.58
          } else {
            28.0
          }
          let base_y = map_y(y0)
          for i in 0..<count {
            let cx = map_x(s.xs[i])
            let py = map_y(s.ys[i])
            let top = if py < base_y { py } else { base_y }
            let h = (base_y - py).abs().max(1.0)
            draw.push(
              @surf.DrawCmd::Rect(
                rect=rect_xywh(cx - bw * 0.5, top, bw, h),
                radius=0.0,
                fill=Some(@surf.Fill::Solid(col)),
                stroke=None,
              ),
            )
          }
        }
      @spec.GeomKind::Bar | @spec.GeomKind::Histogram => {
        let bw = if count > 1 {
          pw / (count.to_double() + 1.3) * 0.58
        } else {
          28.0
        }
        let base_y = map_y(y0)
        for i in 0..<count {
          let cx = map_x(s.xs[i])
          let py = map_y(s.ys[i])
          let top = if py < base_y { py } else { base_y }
          let h = if py < base_y { base_y - py } else { py - base_y }
          let bar_col = th.palette[i % th.palette.length()]
          let use_col = match s.color {
            Some(c) => c
            None => if idx == 0 { bar_col } else { col }
          }
          draw.push(
            @surf.DrawCmd::Rect(
              rect=rect_xywh(
                cx - bw * 0.5,
                top,
                bw,
                if h < 1.0 {
                  1.0
                } else {
                  h
                },
              ),
              radius=0.0,
              fill=Some(@surf.Fill::Solid(use_col)),
              stroke=None,
            ),
          )
        }
      }
    }
    idx = idx + 1
  }
  draw.push(@surf.DrawCmd::PopClip)
  let legend_items : Array[(String, @moonrgba.Color)] = []
  for i in 0..<plot.series.length() {
    let s = plot.series[i]
    if !s.ys.is_empty() && s.name != "Axis" && !s.name.is_empty() {
      let c = match s.color {
        Some(cc) => cc
        None => th.palette[i % th.palette.length()]
      }
      legend_items.push((s.name, c))
    }
  }
  if legend_items.length() > 1 &&
    legend_items.length() <= 6 &&
    !plot.title.is_empty() {
    let mut lx = px_l + pw - 8.0
    let ly = oy + 20.0
    for i = legend_items.length() - 1; i >= 0; i = i - 1 {
      let (name, col) = legend_items[i]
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
  plot_rect
}

///|
/// Compile a `@spec.PlotSpec` into a `moonsurf` `Frame`.
pub fn render_frame(
  plot : @spec.PlotSpec,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
  cols~ : Int32 = 80,
  rows~ : Int32 = 24,
) -> @surf.Frame {
  let th = plot.theme
  let vp = @surf.Viewport::new(width, height, cols~, rows~)
  let draw : Array[@surf.DrawCmd] = []
  let plot_rect = draw_panel_into(
    draw,
    plot,
    0.0,
    0.0,
    width,
    height,
    None,
    None,
  )
  let sem = [
    @surf.SemanticNode::new(
      "plot",
      @surf.Role::CanvasSlot,
      plot_rect,
      label=plot.title,
      value="\{plot.series.length()} series",
    ),
  ]
  @surf.Frame::new(
    vp,
    background=th.background,
    title?=if plot.title.is_empty() { None } else { Some(plot.title) },
    semantic=sem,
    draw~,
  )
}

///|
/// Compile a multi-panel `@grammar.ChartGrid` into a single `moonsurf` `Frame`.
pub fn render_grid_frame(
  grid : @grammar.ChartGrid,
  width~ : Double = 960.0,
  height~ : Double = 560.0,
) -> @surf.Frame {
  let vp = @surf.Viewport::new(width, height)
  let draw : Array[@surf.DrawCmd] = []
  let top_pad = if grid.title.is_empty() { 0.0 } else { 32.0 }
  if !grid.title.is_empty() {
    draw.push(
      @surf.DrawCmd::TextRun(
        x=20.0,
        y=22.0,
        text=grid.title,
        size=16.0,
        font="sans-serif",
        color=grid.theme.text,
        align=@surf.Align::Start,
      ),
    )
  }
  let mut shared_x_bounds : (Double, Double)? = None
  let mut shared_y_bounds : (Double, Double)? = None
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
      shared_x_bounds = Some((gx0, gx1))
    }
    if grid.shared_y {
      shared_y_bounds = Some((gy0, gy1))
    }
  }
  let n_rows = if grid.rows < 1 { 1 } else { grid.rows }
  let n_cols = if grid.cols < 1 { 1 } else { grid.cols }
  let cell_w = width / n_cols.to_double()
  let cell_h = (height - top_pad) / n_rows.to_double()
  let sem : Array[@surf.SemanticNode] = []
  for i in 0..<grid.panels.length() {
    let panel = grid.panels[i]
    let ox = panel.col.to_double() * cell_w
    let oy = top_pad + panel.row.to_double() * cell_h
    let pr = draw_panel_into(
      draw,
      panel.spec,
      ox,
      oy,
      cell_w,
      cell_h,
      shared_x_bounds,
      shared_y_bounds,
    )
    sem.push(
      @surf.SemanticNode::new(
        "panel_\{i}",
        @surf.Role::CanvasSlot,
        pr,
        label=panel.title,
        value="\{panel.spec.series.length()} series",
      ),
    )
  }
  @surf.Frame::new(
    vp,
    background=grid.theme.background,
    title?=if grid.title.is_empty() { None } else { Some(grid.title) },
    semantic=sem,
    draw~,
  )
}

///|
/// Render a `@spec.PlotSpec` directly to an SVG string via `moonsurf/svg`.
pub fn to_svg(
  plot : @spec.PlotSpec,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
) -> String {
  @svg.render(render_frame(plot, width~, height~))
}

///|
/// Render a `@grammar.ChartGrid` directly to an SVG string via `moonsurf/svg`.
pub fn grid_to_svg(
  grid : @grammar.ChartGrid,
  width~ : Double = 960.0,
  height~ : Double = 560.0,
) -> String {
  @svg.render(render_grid_frame(grid, width~, height~))
}

///|
/// Render a `@spec.PlotSpec` to ANSI terminal output via `moonsurf/tty`.
pub fn to_tty(
  plot : @spec.PlotSpec,
  cols~ : Int32 = 80,
  rows~ : Int32 = 24,
) -> String {
  let frame = render_frame(
    plot,
    width=(cols * 8).to_double(),
    height=(rows * 16).to_double(),
    cols~,
    rows~,
  )
  let b = @tty.TtyBackend::new(frame.viewport)
  try! @surf.Backend::present(b, frame)
  b.last_output()
}

///|
/// Export a `PlotSpec`'s compiled draw commands as a backend-agnostic Canvas 2D JSON list.
pub fn to_canvas_commands(
  plot : @spec.PlotSpec,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
) -> Json {
  let frame = render_frame(plot, width~, height~)
  let cmds : Array[Json] = []
  for cmd in frame.draw {
    match cmd {
      @surf.DrawCmd::Rect(rect~, radius~, fill~, stroke~) =>
        cmds.push(
          Json::object({
            "op": Json::string("rect"),
            "x": Json::number(rect.origin.x.to_double()),
            "y": Json::number(rect.origin.y.to_double()),
            "w": Json::number(rect.size.x.to_double()),
            "h": Json::number(rect.size.y.to_double()),
            "radius": Json::number(radius),
            "fill": Json::string(
              match fill {
                Some(@surf.Fill::Solid(c)) =>
                  c.encode(format=@moonrgba.Format::Hex)
                _ => ""
              },
            ),
            "stroke": Json::string(
              match stroke {
                Some(s) => s.color.encode(format=@moonrgba.Format::Hex)
                None => ""
              },
            ),
          }),
        )
      @surf.DrawCmd::Circle(cx~, cy~, r~, fill~, stroke~) =>
        cmds.push(
          Json::object({
            "op": Json::string("circle"),
            "cx": Json::number(cx),
            "cy": Json::number(cy),
            "r": Json::number(r),
            "fill": Json::string(
              match fill {
                Some(@surf.Fill::Solid(c)) =>
                  c.encode(format=@moonrgba.Format::Hex)
                _ => ""
              },
            ),
            "stroke": Json::string(
              match stroke {
                Some(s) => s.color.encode(format=@moonrgba.Format::Hex)
                None => ""
              },
            ),
          }),
        )
      @surf.DrawCmd::TextRun(x~, y~, text~, size~, font~, color~, align~) =>
        cmds.push(
          Json::object({
            "op": Json::string("text"),
            "x": Json::number(x),
            "y": Json::number(y),
            "text": Json::string(text),
            "size": Json::number(size),
            "font": Json::string(font),
            "color": Json::string(color.encode(format=@moonrgba.Format::Hex)),
            "align": Json::string(
              match align {
                @surf.Align::Start => "start"
                @surf.Align::Center => "center"
                @surf.Align::End => "end"
              },
            ),
          }),
        )
      @surf.DrawCmd::Path(ops~, fill~, stroke~) => {
        let jops : Array[Json] = []
        for op in ops {
          match op {
            @surf.PathOp::MoveTo(x, y) =>
              jops.push(
                Json::array([
                  Json::string("M"),
                  Json::number(x),
                  Json::number(y),
                ]),
              )
            @surf.PathOp::LineTo(x, y) =>
              jops.push(
                Json::array([
                  Json::string("L"),
                  Json::number(x),
                  Json::number(y),
                ]),
              )
            @surf.PathOp::Close => jops.push(Json::array([Json::string("Z")]))
            _ => ()
          }
        }
        cmds.push(
          Json::object({
            "op": Json::string("path"),
            "ops": Json::array(jops),
            "fill": Json::string(
              match fill {
                Some(@surf.Fill::Solid(c)) =>
                  c.encode(format=@moonrgba.Format::Hex)
                _ => ""
              },
            ),
            "stroke": Json::string(
              match stroke {
                Some(s) => s.color.encode(format=@moonrgba.Format::Hex)
                None => ""
              },
            ),
          }),
        )
      }
      @surf.DrawCmd::PushClip(rect) =>
        cmds.push(
          Json::object({
            "op": Json::string("clip"),
            "x": Json::number(rect.origin.x.to_double()),
            "y": Json::number(rect.origin.y.to_double()),
            "w": Json::number(rect.size.x.to_double()),
            "h": Json::number(rect.size.y.to_double()),
          }),
        )
      @surf.DrawCmd::PopClip =>
        cmds.push(Json::object({ "op": Json::string("restore") }))
      _ => ()
    }
  }
  Json::object({
    "width": Json::number(width),
    "height": Json::number(height),
    "background": Json::string(
      frame.background.encode(format=@moonrgba.Format::Hex),
    ),
    "commands": Json::array(cmds),
  })
}

///|
fn pdf_num(v : Double) -> String {
  let r = (v * 100.0).round() / 100.0
  "\{r}"
}

///|
fn pdf_escape(s : String) -> String {
  let out = StringBuilder()
  for ch in s {
    match ch {
      '(' => out.write_string("\\(")
      ')' => out.write_string("\\)")
      '\\' => out.write_string("\\\\")
      c =>
        if c.to_int() >= 32 && c.to_int() <= 126 {
          out.write_char(c)
        } else {
          out.write_char('?')
        }
    }
  }
  out.to_string()
}

///|
fn pdf_rgb(c : @moonrgba.Color) -> String {
  let (r, g, b) = c.rgb8()
  "\{pdf_num(r.to_double() / 255.0)} \{pdf_num(g.to_double() / 255.0)} \{pdf_num(b.to_double() / 255.0)}"
}

///|
/// Export a `@spec.PlotSpec` as a self-contained vector PDF 1.4 byte buffer.
pub fn to_pdf(
  plot : @spec.PlotSpec,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
) -> Bytes {
  let frame = render_frame(plot, width~, height~)
  let stream = StringBuilder()
  stream.write_string(
    "\{pdf_rgb(frame.background)} rg 0 0 \{pdf_num(width)} \{pdf_num(height)} re f\n",
  )
  for cmd in frame.draw {
    match cmd {
      @surf.DrawCmd::PushClip(rect) => {
        let rx = rect.origin.x.to_double()
        let ry = height - rect.origin.y.to_double() - rect.size.y.to_double()
        stream.write_string(
          "q \{pdf_num(rx)} \{pdf_num(ry)} \{pdf_num(rect.size.x.to_double())} \{pdf_num(rect.size.y.to_double())} re W n\n",
        )
      }
      @surf.DrawCmd::PopClip => stream.write_string("Q\n")
      @surf.DrawCmd::Rect(rect~, fill~, stroke~, ..) => {
        let rx = rect.origin.x.to_double()
        let ry = height - rect.origin.y.to_double() - rect.size.y.to_double()
        let rw = rect.size.x.to_double()
        let rh = rect.size.y.to_double()
        match (fill, stroke) {
          (Some(@surf.Fill::Solid(fc)), Some(st)) =>
            stream.write_string(
              "\{pdf_rgb(fc)} rg \{pdf_rgb(st.color)} RG \{pdf_num(st.width)} w \{pdf_num(rx)} \{pdf_num(ry)} \{pdf_num(rw)} \{pdf_num(rh)} re B\n",
            )
          (Some(@surf.Fill::Solid(fc)), None) =>
            stream.write_string(
              "\{pdf_rgb(fc)} rg \{pdf_num(rx)} \{pdf_num(ry)} \{pdf_num(rw)} \{pdf_num(rh)} re f\n",
            )
          (None, Some(st)) =>
            stream.write_string(
              "\{pdf_rgb(st.color)} RG \{pdf_num(st.width)} w \{pdf_num(rx)} \{pdf_num(ry)} \{pdf_num(rw)} \{pdf_num(rh)} re S\n",
            )
          _ => ()
        }
      }
      @surf.DrawCmd::Circle(cx~, cy~, r~, fill~, ..) => {
        let py = height - cy
        let k = 0.55228475 * r
        match fill {
          Some(@surf.Fill::Solid(fc)) => {
            stream.write_string("\{pdf_rgb(fc)} rg ")
            stream.write_string("\{pdf_num(cx + r)} \{pdf_num(py)} m ")
            stream.write_string(
              "\{pdf_num(cx + r)} \{pdf_num(py + k)} \{pdf_num(cx + k)} \{pdf_num(py + r)} \{pdf_num(cx)} \{pdf_num(py + r)} c ",
            )
            stream.write_string(
              "\{pdf_num(cx - k)} \{pdf_num(py + r)} \{pdf_num(cx - r)} \{pdf_num(py + k)} \{pdf_num(cx - r)} \{pdf_num(py)} c ",
            )
            stream.write_string(
              "\{pdf_num(cx - r)} \{pdf_num(py - k)} \{pdf_num(cx - k)} \{pdf_num(py - r)} \{pdf_num(cx)} \{pdf_num(py - r)} c ",
            )
            stream.write_string(
              "\{pdf_num(cx + k)} \{pdf_num(py - r)} \{pdf_num(cx + r)} \{pdf_num(py - k)} \{pdf_num(cx + r)} \{pdf_num(py)} c f\n",
            )
          }
          _ => ()
        }
      }
      @surf.DrawCmd::Path(ops~, fill~, stroke~) => {
        if ops.is_empty() {
          continue
        }
        for op in ops {
          match op {
            @surf.PathOp::MoveTo(x, y) =>
              stream.write_string("\{pdf_num(x)} \{pdf_num(height - y)} m ")
            @surf.PathOp::LineTo(x, y) =>
              stream.write_string("\{pdf_num(x)} \{pdf_num(height - y)} l ")
            @surf.PathOp::Close => stream.write_string("h ")
            _ => ()
          }
        }
        match (fill, stroke) {
          (Some(@surf.Fill::Solid(fc)), Some(st)) =>
            stream.write_string(
              "\{pdf_rgb(fc)} rg \{pdf_rgb(st.color)} RG \{pdf_num(st.width)} w B\n",
            )
          (Some(@surf.Fill::Solid(fc)), None) =>
            stream.write_string("\{pdf_rgb(fc)} rg f\n")
          (None, Some(st)) =>
            stream.write_string(
              "\{pdf_rgb(st.color)} RG \{pdf_num(st.width)} w S\n",
            )
          _ => stream.write_string("n\n")
        }
      }
      @surf.DrawCmd::TextRun(x~, y~, text~, size~, color~, ..) =>
        stream.write_string(
          "BT /F1 \{pdf_num(size)} Tf \{pdf_rgb(color)} rg \{pdf_num(x)} \{pdf_num(height - y)} Td (\{pdf_escape(text)}) Tj ET\n",
        )
      _ => ()
    }
  }
  let body = stream.to_string()
  let objs = [
    "<< /Type /Catalog /Pages 2 0 R >>",
    "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
    "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 \{pdf_num(width)} \{pdf_num(height)}] /Resources << /Font << /F1 4 0 R >> >> /Contents 5 0 R >>",
    "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>",
    "<< /Length \{body.length()} >>\nstream\n\{body}endstream",
  ]
  let out = StringBuilder()
  out.write_string("%PDF-1.4\n")
  let offsets : Array[Int32] = []
  for i in 0..<objs.length() {
    offsets.push(out.to_string().length())
    out.write_string("\{i + 1} 0 obj\n\{objs[i]}\nendobj\n")
  }
  let xref_pos = out.to_string().length()
  out.write_string("xref\n0 \{objs.length() + 1}\n0000000000 65535 f \n")
  for off in offsets {
    let s = "\{off}"
    let mut padded = ""
    for _ in s.length()..<10 {
      padded = padded + "0"
    }
    out.write_string("\{padded}\{s} 00000 n \n")
  }
  out.write_string(
    "trailer\n<< /Size \{objs.length() + 1} /Root 1 0 R >>\nstartxref\n\{xref_pos}\n%%EOF\n",
  )
  let text = out.to_string()
  Bytes::makei(text.length(), fn(i) { (text[i].to_int() & 0xFF).to_byte() })
}

///|
fn blend_px(
  buf : FixedArray[Byte],
  w : Int32,
  h : Int32,
  x : Int32,
  y : Int32,
  r : Int32,
  g : Int32,
  b : Int32,
  a : Double,
  clip : (Int32, Int32, Int32, Int32),
) -> Unit {
  if x < clip.0 ||
    x >= clip.2 ||
    y < clip.1 ||
    y >= clip.3 ||
    x < 0 ||
    x >= w ||
    y < 0 ||
    y >= h {
    return
  }
  let idx = (y * w + x) * 4
  let inv = 1.0 - a
  let nr = (buf[idx].to_int().to_double() * inv + r.to_double() * a)
    .round()
    .to_int()
  let ng = (buf[idx + 1].to_int().to_double() * inv + g.to_double() * a)
    .round()
    .to_int()
  let nb = (buf[idx + 2].to_int().to_double() * inv + b.to_double() * a)
    .round()
    .to_int()
  let clamp = fn(v : Int32) -> Byte {
    if v < 0 {
      b'\x00'
    } else if v > 255 {
      b'\xFF'
    } else {
      v.to_byte()
    }
  }
  buf[idx] = clamp(nr)
  buf[idx + 1] = clamp(ng)
  buf[idx + 2] = clamp(nb)
  buf[idx + 3] = b'\xFF'
}

///|
fn draw_line_soft(
  buf : FixedArray[Byte],
  w : Int32,
  h : Int32,
  x0 : Double,
  y0 : Double,
  x1 : Double,
  y1 : Double,
  col : @moonrgba.Color,
  lw : Double,
  clip : (Int32, Int32, Int32, Int32),
) -> Unit {
  let (r, g, b) = col.rgb8()
  let dx = x1 - x0
  let dy = y1 - y0
  let steps = dx.abs().max(dy.abs()).ceil().to_int().max(1)
  let rad = (lw * 0.5).floor().to_int()
  for s in 0..<=steps {
    let t = s.to_double() / steps.to_double()
    let px = (x0 + dx * t).round().to_int()
    let py = (y0 + dy * t).round().to_int()
    for oy in -rad..<=rad {
      for ox in -rad..<=rad {
        blend_px(buf, w, h, px + ox, py + oy, r, g, b, col.alpha, clip)
      }
    }
  }
}

///|
fn fill_poly_soft(
  buf : FixedArray[Byte],
  w : Int32,
  h : Int32,
  pts : Array[(Double, Double)],
  col : @moonrgba.Color,
  clip : (Int32, Int32, Int32, Int32),
) -> Unit {
  if pts.length() < 3 {
    return
  }
  let (r, g, b) = col.rgb8()
  let mut y_min = pts[0].1
  let mut y_max = pts[0].1
  for p in pts {
    if p.1 < y_min {
      y_min = p.1
    }
    if p.1 > y_max {
      y_max = p.1
    }
  }
  let iy0 = y_min.floor().to_int().max(clip.1)
  let iy1 = y_max.ceil().to_int().min(clip.3 - 1)
  for y in iy0..<=iy1 {
    let yf = y.to_double() + 0.5
    let xs : Array[Double] = []
    let n = pts.length()
    for i in 0..<n {
      let a = pts[i]
      let bb = pts[(i + 1) % n]
      if (a.1 <= yf && bb.1 > yf) || (bb.1 <= yf && a.1 > yf) {
        xs.push(a.0 + (yf - a.1) / (bb.1 - a.1) * (bb.0 - a.0))
      }
    }
    xs.sort()
    let mut k = 0
    while k + 1 < xs.length() {
      let ix0 = xs[k].ceil().to_int().max(clip.0)
      let ix1 = xs[k + 1].floor().to_int().min(clip.2 - 1)
      for x in ix0..<=ix1 {
        blend_px(buf, w, h, x, y, r, g, b, col.alpha, clip)
      }
      k = k + 2
    }
  }
}

///|
/// Rasterise a `@spec.PlotSpec` into packed RGBA8 pixels `[width * height * 4]`.
pub fn to_rgba(
  plot : @spec.PlotSpec,
  width~ : Int32 = 320,
  height~ : Int32 = 200,
) -> Bytes {
  let w = if width < 1 { 1 } else { width }
  let h = if height < 1 { 1 } else { height }
  let frame = render_frame(plot, width=w.to_double(), height=h.to_double())
  let buf = FixedArray::make(w * h * 4, b'\xFF')
  let (br, bg, bb) = frame.background.rgb8()
  for i in 0..<(w * h) {
    let idx = i * 4
    buf[idx] = br.to_byte()
    buf[idx + 1] = bg.to_byte()
    buf[idx + 2] = bb.to_byte()
    buf[idx + 3] = b'\xFF'
  }
  let full_clip = (0, 0, w, h)
  let clips : Array[(Int32, Int32, Int32, Int32)] = [full_clip]
  for cmd in frame.draw {
    let clip = clips[clips.length() - 1]
    match cmd {
      @surf.DrawCmd::PushClip(rect) => {
        let x0 = rect.origin.x.to_double().floor().to_int().max(clip.0)
        let y0 = rect.origin.y.to_double().floor().to_int().max(clip.1)
        let x1 = (rect.origin.x + rect.size.x)
          .to_double()
          .ceil()
          .to_int()
          .min(clip.2)
        let y1 = (rect.origin.y + rect.size.y)
          .to_double()
          .ceil()
          .to_int()
          .min(clip.3)
        clips.push((x0, y0, x1, y1))
      }
      @surf.DrawCmd::PopClip => if clips.length() > 1 { ignore(clips.pop()) }
      @surf.DrawCmd::Rect(rect~, fill~, stroke~, ..) => {
        let x0 = rect.origin.x.to_double().round().to_int()
        let y0 = rect.origin.y.to_double().round().to_int()
        let x1 = (rect.origin.x + rect.size.x).to_double().round().to_int()
        let y1 = (rect.origin.y + rect.size.y).to_double().round().to_int()
        match fill {
          Some(@surf.Fill::Solid(fc)) => {
            let (r, g, b) = fc.rgb8()
            for y in y0.max(clip.1)..<y1.min(clip.3) {
              for x in x0.max(clip.0)..<x1.min(clip.2) {
                blend_px(buf, w, h, x, y, r, g, b, fc.alpha, clip)
              }
            }
          }
          _ => ()
        }
        match stroke {
          Some(st) => {
            draw_line_soft(
              buf,
              w,
              h,
              x0.to_double(),
              y0.to_double(),
              x1.to_double(),
              y0.to_double(),
              st.color,
              st.width,
              clip,
            )
            draw_line_soft(
              buf,
              w,
              h,
              x1.to_double(),
              y0.to_double(),
              x1.to_double(),
              y1.to_double(),
              st.color,
              st.width,
              clip,
            )
            draw_line_soft(
              buf,
              w,
              h,
              x1.to_double(),
              y1.to_double(),
              x0.to_double(),
              y1.to_double(),
              st.color,
              st.width,
              clip,
            )
            draw_line_soft(
              buf,
              w,
              h,
              x0.to_double(),
              y1.to_double(),
              x0.to_double(),
              y0.to_double(),
              st.color,
              st.width,
              clip,
            )
          }
          None => ()
        }
      }
      @surf.DrawCmd::Circle(cx~, cy~, r~, fill~, ..) =>
        match fill {
          Some(@surf.Fill::Solid(fc)) => {
            let (cr, cg, cb) = fc.rgb8()
            let r2 = r * r
            let ir = r.ceil().to_int()
            let icx = cx.round().to_int()
            let icy = cy.round().to_int()
            for dy in -ir..<=ir {
              for dx in -ir..<=ir {
                if (dx * dx + dy * dy).to_double() <= r2 {
                  blend_px(
                    buf,
                    w,
                    h,
                    icx + dx,
                    icy + dy,
                    cr,
                    cg,
                    cb,
                    fc.alpha,
                    clip,
                  )
                }
              }
            }
          }
          _ => ()
        }
      @surf.DrawCmd::Path(ops~, fill~, stroke~) => {
        let sub : Array[(Double, Double)] = []
        let mut cur = (0.0, 0.0)
        for op in ops {
          match op {
            @surf.PathOp::MoveTo(x, y) => {
              if fill is Some(@surf.Fill::Solid(fc)) && sub.length() >= 3 {
                fill_poly_soft(buf, w, h, sub, fc, clip)
              }
              sub.clear()
              sub.push((x, y))
              cur = (x, y)
            }
            @surf.PathOp::LineTo(x, y) => {
              match stroke {
                Some(st) =>
                  draw_line_soft(
                    buf,
                    w,
                    h,
                    cur.0,
                    cur.1,
                    x,
                    y,
                    st.color,
                    st.width,
                    clip,
                  )
                None => ()
              }
              sub.push((x, y))
              cur = (x, y)
            }
            @surf.PathOp::Close => {
              if !sub.is_empty() {
                match stroke {
                  Some(st) =>
                    draw_line_soft(
                      buf,
                      w,
                      h,
                      cur.0,
                      cur.1,
                      sub[0].0,
                      sub[0].1,
                      st.color,
                      st.width,
                      clip,
                    )
                  None => ()
                }
              }
              if fill is Some(@surf.Fill::Solid(fc)) && sub.length() >= 3 {
                fill_poly_soft(buf, w, h, sub, fc, clip)
              }
              sub.clear()
            }
            _ => ()
          }
        }
        if fill is Some(@surf.Fill::Solid(fc)) && sub.length() >= 3 {
          fill_poly_soft(buf, w, h, sub, fc, clip)
        }
      }
      _ => ()
    }
  }
  Bytes::makei(w * h * 4, fn(i) { buf[i] })
}

///|
fn push_u32_be(out : Array[Byte], v : UInt32) -> Unit {
  out.push(((v >> 24) & 0xFFU).to_byte())
  out.push(((v >> 16) & 0xFFU).to_byte())
  out.push(((v >> 8) & 0xFFU).to_byte())
  out.push((v & 0xFFU).to_byte())
}

///|
fn crc32(data : Array[Byte]) -> UInt32 {
  let mut c : UInt32 = 0xFFFFFFFFU
  for b in data {
    c = c ^ b.to_uint()
    for _ in 0..<8 {
      if (c & 1U) != 0U {
        c = 0xEDB88320U ^ (c >> 1)
      } else {
        c = c >> 1
      }
    }
  }
  c ^ 0xFFFFFFFFU
}

///|
fn adler32(data : Array[Byte]) -> UInt32 {
  let mut a : UInt32 = 1U
  let mut b : UInt32 = 0U
  for byte in data {
    a = (a + byte.to_uint()) % 65521U
    b = (b + a) % 65521U
  }
  (b << 16) | a
}

///|
fn push_png_chunk(out : Array[Byte], tag : String, data : Array[Byte]) -> Unit {
  push_u32_be(out, data.length().reinterpret_as_uint())
  let typed : Array[Byte] = Array(capacity=4 + data.length())
  for i in 0..<4 {
    typed.push((tag[i].to_int() & 0xFF).to_byte())
  }
  for b in data {
    typed.push(b)
  }
  for b in typed {
    out.push(b)
  }
  push_u32_be(out, crc32(typed))
}

///|
/// Encode a `@spec.PlotSpec` directly to a valid standalone PNG byte buffer.
pub fn to_png(
  plot : @spec.PlotSpec,
  width~ : Int32 = 320,
  height~ : Int32 = 200,
) -> Bytes {
  let w = if width < 1 { 1 } else { width }
  let h = if height < 1 { 1 } else { height }
  let rgba = to_rgba(plot, width=w, height=h)
  let raw : Array[Byte] = Array(capacity=h * (1 + w * 4))
  let row_bytes = w * 4
  for y in 0..<h {
    raw.push(b'\x00')
    let base = y * row_bytes
    for x in 0..<row_bytes {
      raw.push(rgba[base + x])
    }
  }
  let zbuf : Array[Byte] = [b'\x78', b'\x01']
  let mut pos = 0
  let max_blk = 65535
  while pos < raw.length() {
    let rem = raw.length() - pos
    let len = if rem > max_blk { max_blk } else { rem }
    let bfinal = if pos + len >= raw.length() { b'\x01' } else { b'\x00' }
    zbuf.push(bfinal)
    let len_u = len.reinterpret_as_uint()
    let nlen_u = len_u ^ 0xFFFFU
    zbuf.push((len_u & 0xFFU).to_byte())
    zbuf.push(((len_u >> 8) & 0xFFU).to_byte())
    zbuf.push((nlen_u & 0xFFU).to_byte())
    zbuf.push(((nlen_u >> 8) & 0xFFU).to_byte())
    for i in 0..<len {
      zbuf.push(raw[pos + i])
    }
    pos = pos + len
  }
  push_u32_be(zbuf, adler32(raw))
  let out : Array[Byte] = [
    b'\x89', b'\x50', b'\x4E', b'\x47', b'\x0D', b'\x0A', b'\x1A', b'\x0A',
  ]
  let ihdr : Array[Byte] = []
  push_u32_be(ihdr, w.reinterpret_as_uint())
  push_u32_be(ihdr, h.reinterpret_as_uint())
  ihdr.push(b'\x08') // bit depth
  ihdr.push(b'\x06') // RGBA
  ihdr.push(b'\x00') // compression
  ihdr.push(b'\x00') // filter
  ihdr.push(b'\x00') // interlace
  push_png_chunk(out, "IHDR", ihdr)
  push_png_chunk(out, "IDAT", zbuf)
  push_png_chunk(out, "IEND", [])
  Bytes::makei(out.length(), fn(i) { out[i] })
}
