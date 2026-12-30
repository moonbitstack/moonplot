// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn draw_series_mark(
  draw : Array[@surf.DrawCmd],
  s : @spec.Series,
  idx : Int32,
  ctx : @spec.MarkContext,
) -> Unit {
  let th = ctx.theme
  let col = match s.color {
    Some(c) => c
    None => th.palette[idx % th.palette.length()]
  }
  let count = if s.xs.length() < s.ys.length() {
    s.xs.length()
  } else {
    s.ys.length()
  }
  let map_x = fn(x : Double) { ctx.project(x, ctx.y0).0 }
  let map_y = fn(y : Double) { ctx.project(ctx.x0, y).1 }
  match s.kind {
    @spec.GeomKind::Custom(renderer) =>
      emit_custom_cmds(draw, renderer.render_mark(s, ctx, col))
    @spec.GeomKind::Line | @spec.GeomKind::Area =>
      if count > 0 {
        let ops : Array[@surf.PathOp] = []
        for i in 0..<count {
          let (px, py) = ctx.project(s.xs[i], s.ys[i])
          ops.push(
            if i == 0 {
              @surf.PathOp::MoveTo(px, py)
            } else {
              @surf.PathOp::LineTo(px, py)
            },
          )
        }
        if s.kind == @spec.GeomKind::Area {
          let base_y = map_y(ctx.y0)
          ops.push(@surf.PathOp::LineTo(map_x(s.xs[count - 1]), base_y))
          ops.push(@surf.PathOp::LineTo(map_x(s.xs[0]), base_y))
          ops.push(@surf.PathOp::Close)
          let (r, g, b) = col.rgb8()
          draw.push(
            @surf.DrawCmd::Path(
              ops~,
              fill=Some(
                @surf.Fill::Solid(@moonrgba.Color::rgb(r, g, b, alpha=0.2)),
              ),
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
    @spec.GeomKind::Ribbon
    | @spec.GeomKind::ErrorBand
    | @spec.GeomKind::Violin
    | @spec.GeomKind::Raincloud
    | @spec.GeomKind::Radar =>
      if count > 1 {
        let ops : Array[@surf.PathOp] = []
        for i in 0..<count {
          let (px, py) = ctx.project(s.xs[i], s.ys[i])
          ops.push(
            if i == 0 {
              @surf.PathOp::MoveTo(px, py)
            } else {
              @surf.PathOp::LineTo(px, py)
            },
          )
        }
        ops.push(@surf.PathOp::Close)
        let (r, g, b) = col.rgb8()
        let is_poly = s.kind == @spec.GeomKind::Violin ||
          s.kind == @spec.GeomKind::Raincloud ||
          s.kind == @spec.GeomKind::Radar
        let fill_a = if is_poly { 0.3 } else { col.alpha }
        let stroke_opt = if is_poly {
          Some(@surf.Stroke::new(col, width=s.stroke_width))
        } else {
          None
        }
        draw.push(
          @surf.DrawCmd::Path(
            ops~,
            fill=Some(
              @surf.Fill::Solid(@moonrgba.Color::rgb(r, g, b, alpha=fill_a)),
            ),
            stroke=stroke_opt,
          ),
        )
      }
    @spec.GeomKind::Scatter =>
      for i in 0..<count {
        let (cx, cy) = ctx.project(s.xs[i], s.ys[i])
        draw.push(
          @surf.DrawCmd::Circle(
            cx~,
            cy~,
            r=if s.point_radius > 0.0 { s.point_radius } else { 4.0 },
            fill=Some(@surf.Fill::Solid(col)),
            stroke=None,
          ),
        )
      }
    @spec.GeomKind::Segment
    | @spec.GeomKind::Contour
    | @spec.GeomKind::Sankey => {
      let mut i = 0
      while i + 1 < count {
        let (x0, y0) = ctx.project(s.xs[i], s.ys[i])
        let (x1, y1) = ctx.project(s.xs[i + 1], s.ys[i + 1])
        draw.push(
          @surf.DrawCmd::Path(
            ops=[@surf.PathOp::MoveTo(x0, y0), @surf.PathOp::LineTo(x1, y1)],
            fill=None,
            stroke=Some(
              @surf.Stroke::new(
                if s.kind == @spec.GeomKind::Sankey {
                  th.palette[i / 2 % th.palette.length()].with_alpha(0.6)
                } else {
                  col
                },
                width=if s.kind == @spec.GeomKind::Sankey {
                  6.0
                } else {
                  s.stroke_width
                },
              ),
            ),
          ),
        )
        i = i + 2
      }
    }
    @spec.GeomKind::Treemap => {
      let mut i = 0
      while i + 1 < count {
        let x0 = ctx.pad_l + s.xs[i] * ctx.plot_w
        let y0 = ctx.pad_t + s.ys[i] * ctx.plot_h
        let x1 = ctx.pad_l + s.xs[i + 1] * ctx.plot_w
        let y1 = ctx.pad_t + s.ys[i + 1] * ctx.plot_h
        let fc = th.palette[i / 2 % th.palette.length()]
        draw.push(
          @surf.DrawCmd::Rect(
            rect=rect_xywh(x0, y0, (x1 - x0).max(1.0), (y1 - y0).max(1.0)),
            radius=0.0,
            fill=Some(@surf.Fill::Solid(fc.with_alpha(0.85))),
            stroke=Some(@surf.Stroke::new(th.panel, width=1.5)),
          ),
        )
        i = i + 2
      }
    }
    @spec.GeomKind::Candlestick => {
      let n_c = count / 4
      let bw = if n_c > 1 {
        ctx.plot_w / (n_c.to_double() + 1.0) * 0.5
      } else {
        18.0
      }
      let mut i = 0
      while i + 3 < count {
        let cx = map_x(s.xs[i])
        let py_o = map_y(s.ys[i])
        let py_h = map_y(s.ys[i + 1])
        let py_l = map_y(s.ys[i + 2])
        let py_c = map_y(s.ys[i + 3])
        let up = s.ys[i + 3] >= s.ys[i]
        let ccol = if up {
          @moonrgba.Color::rgb(16, 185, 129)
        } else {
          @moonrgba.Color::rgb(225, 29, 72)
        }
        draw.push(
          @surf.DrawCmd::Path(
            ops=[@surf.PathOp::MoveTo(cx, py_h), @surf.PathOp::LineTo(cx, py_l)],
            fill=None,
            stroke=Some(@surf.Stroke::new(ccol, width=1.5)),
          ),
        )
        let top = if py_c < py_o { py_c } else { py_o }
        draw.push(
          @surf.DrawCmd::Rect(
            rect=rect_xywh(cx - bw * 0.5, top, bw, (py_c - py_o).abs().max(2.0)),
            radius=0.0,
            fill=Some(@surf.Fill::Solid(ccol)),
            stroke=None,
          ),
        )
        i = i + 4
      }
    }
    @spec.GeomKind::ErrorBar => {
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
              @surf.PathOp::MoveTo(px - 5.0, py_lo),
              @surf.PathOp::LineTo(px + 5.0, py_lo),
              @surf.PathOp::MoveTo(px - 5.0, py_hi),
              @surf.PathOp::LineTo(px + 5.0, py_hi),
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
      let n = if count < s.labels.length() { count } else { s.labels.length() }
      let sz = if s.point_radius > 4.0 { s.point_radius } else { 10.0 }
      if s.stroke_width == 0.0 && n > 0 {
        let anchors : Array[(Double, Double, String)] = Array(capacity=n)
        for i in 0..<n {
          let (px, py) = ctx.project(s.xs[i], s.ys[i])
          anchors.push((px, py, s.labels[i]))
        }
        let placed = place_labels(
          anchors,
          vp_x0=ctx.pad_l,
          vp_y0=ctx.pad_t,
          vp_x1=ctx.pad_l + ctx.plot_w,
          vp_y1=ctx.pad_t + ctx.plot_h,
          font_size=sz,
        )
        for pl in placed {
          if pl.needs_leader {
            draw.push(
              @surf.DrawCmd::Path(
                ops=[
                  @surf.PathOp::MoveTo(pl.anchor_x, pl.anchor_y),
                  @surf.PathOp::LineTo(pl.x, pl.y + pl.h * 0.5),
                ],
                fill=None,
                stroke=Some(@surf.Stroke::new(col.with_alpha(0.6), width=0.8)),
              ),
            )
          }
          draw.push(
            @surf.DrawCmd::TextRun(
              x=pl.x,
              y=pl.y + sz,
              text=pl.text,
              size=sz,
              font="sans-serif",
              color=col,
              align=@surf.Align::Start,
            ),
          )
        }
      } else {
        for i in 0..<n {
          let (px, py) = ctx.project(s.xs[i], s.ys[i])
          draw.push(
            @surf.DrawCmd::TextRun(
              x=px + 4.0,
              y=py + 3.0,
              text=s.labels[i],
              size=sz,
              font="sans-serif",
              color=col,
              align=@surf.Align::Start,
            ),
          )
        }
      }
    }
    @spec.GeomKind::Heatmap | @spec.GeomKind::Clustermap =>
      draw_heatmap(draw, s, count, ctx)
    @spec.GeomKind::BoxPlot => draw_boxplot(draw, s, count, col, ctx)
    @spec.GeomKind::Bar
    | @spec.GeomKind::Histogram
    | @spec.GeomKind::Sunburst => {
      let bw = if count > 1 {
        ctx.plot_w / (count.to_double() + 1.3) * 0.58
      } else {
        28.0
      }
      let base_y = map_y(ctx.y0)
      for i in 0..<count {
        let cx = map_x(s.xs[i])
        let py = map_y(s.ys[i])
        let top = if py < base_y { py } else { base_y }
        let h = (base_y - py).abs().max(1.0)
        let use_col = match s.color {
          Some(c) => c
          None =>
            if idx == 0 {
              th.palette[i % th.palette.length()]
            } else {
              col
            }
        }
        draw.push(
          @surf.DrawCmd::Rect(
            rect=rect_xywh(cx - bw * 0.5, top, bw, h),
            radius=0.0,
            fill=Some(@surf.Fill::Solid(use_col)),
            stroke=None,
          ),
        )
      }
    }
  }
}
