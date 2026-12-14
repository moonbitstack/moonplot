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
fn data_bounds(spec : @spec.PlotSpec) -> (Double, Double, Double, Double, Bool) {
  let mut min_x = 0.0
  let mut max_x = 1.0
  let mut min_y = 0.0
  let mut max_y = 1.0
  let mut has_x = false
  let mut has_y = false
  let mut has_bars = false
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
      _ => ()
    }
  }
  if has_bars {
    min_x = min_x - 0.65
    max_x = max_x + 0.65
    max_y = if max_y > 0.0 { max_y * 1.1 } else { 1.0 }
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
  let plot_rect = rect_xywh(pad_l, pad_t, pw, ph)
  let draw : Array[@surf.DrawCmd] = []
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
        x=pad_l,
        y=22.0,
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
        x=pad_l,
        y=39.0,
        text=plot.subtitle,
        size=10.5,
        font="monospace",
        color=th.axis,
        align=@surf.Align::Start,
      ),
    )
  }
  let (x0, x1, y0, y1, has_bars) = data_bounds(plot)
  let x_ticks = @spec.nice_ticks(x0, x1, count=5)
  let y_ticks = @spec.nice_ticks(y0, y1, count=5)
  let map_x = fn(x : Double) { pad_l + (x - x0) / (x1 - x0) * pw }
  let map_y = fn(y : Double) { pad_t + ph - (y - y0) / (y1 - y0) * ph }
  for yt in y_ticks {
    let py = map_y(yt)
    if py >= pad_t && py <= pad_t + ph {
      draw.push(
        @surf.DrawCmd::Path(
          ops=[
            @surf.PathOp::MoveTo(pad_l, py),
            @surf.PathOp::LineTo(pad_l + pw, py),
          ],
          fill=None,
          stroke=Some(@surf.Stroke::new(th.grid, width=1.0)),
        ),
      )
      draw.push(
        @surf.DrawCmd::TextRun(
          x=pad_l - 8.0,
          y=py + 3.5,
          text="\{yt}",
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
    if !s.labels.is_empty() {
      has_cat_labels = true
      let n = if s.xs.length() < s.labels.length() {
        s.xs.length()
      } else {
        s.labels.length()
      }
      for i in 0..<n {
        let px = map_x(s.xs[i])
        if px >= pad_l && px <= pad_l + pw {
          draw.push(
            @surf.DrawCmd::TextRun(
              x=px,
              y=pad_t + ph + 16.0,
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
  if !has_cat_labels && !has_bars {
    for xt in x_ticks {
      let px = map_x(xt)
      if px >= pad_l && px <= pad_l + pw {
        draw.push(
          @surf.DrawCmd::Path(
            ops=[
              @surf.PathOp::MoveTo(px, pad_t),
              @surf.PathOp::LineTo(px, pad_t + ph),
            ],
            fill=None,
            stroke=Some(@surf.Stroke::new(th.grid, width=1.0)),
          ),
        )
        draw.push(
          @surf.DrawCmd::TextRun(
            x=px,
            y=pad_t + ph + 16.0,
            text="\{xt}",
            size=9.5,
            font="monospace",
            color=th.axis,
            align=@surf.Align::Center,
          ),
        )
      }
    }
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
            let fill_col = @moonrgba.Color::rgb(
              col.rgb8().0,
              col.rgb8().1,
              col.rgb8().2,
              alpha=0.2,
            )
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
      @spec.GeomKind::Bar
      | @spec.GeomKind::Histogram
      | @spec.GeomKind::Heatmap
      | @spec.GeomKind::BoxPlot => {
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
/// Render a `@spec.PlotSpec` directly to an SVG string via `moonsurf/svg`.
pub fn to_svg(
  plot : @spec.PlotSpec,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
) -> String {
  @svg.render(render_frame(plot, width~, height~))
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
