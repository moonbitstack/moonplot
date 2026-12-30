// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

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
      | @spec.GeomKind::Clustermap
      | @spec.GeomKind::Text
      | @spec.GeomKind::Contour
      | @spec.GeomKind::Treemap
      | @spec.GeomKind::Sankey
      | @spec.GeomKind::Sunburst
      | @spec.GeomKind::Radar => continue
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
  let ctx : @spec.MarkContext = {
    pad_l: px_l,
    pad_t: py_t,
    plot_w: pw,
    plot_h: ph,
    x0,
    x1,
    y0,
    y1,
    x_scale: plot.x_scale,
    y_scale: plot.y_scale,
    theme: th,
  }
  let mut idx = 0
  for s in plot.series {
    draw_series_mark(draw, s, idx, ctx)
    idx = idx + 1
  }
  draw.push(@surf.DrawCmd::PopClip)
  draw_legend(draw, plot, px_l, pw, oy)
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
  let (sx, sy) = compute_shared_bounds(grid)
  let n_rows = if grid.rows < 1 { 1 } else { grid.rows }
  let n_cols = if grid.cols < 1 { 1 } else { grid.cols }
  let cell_w = width / n_cols.to_double()
  let cell_h = (height - top_pad) / n_rows.to_double()
  let sem : Array[@surf.SemanticNode] = []
  for i in 0..<grid.panels.length() {
    let panel = grid.panels[i]
    let ox = panel.col.to_double() * cell_w
    let oy = top_pad + panel.row.to_double() * cell_h
    let pr = draw_panel_into(draw, panel.spec, ox, oy, cell_w, cell_h, sx, sy)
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
