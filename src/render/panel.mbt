// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn emit_custom_cmds(
  draw : Array[@surf.DrawCmd],
  cmds : Array[@spec.MarkCmd],
) -> Unit {
  for cmd in cmds {
    match cmd {
      @spec.MarkCmd::Line(x0~, y0~, x1~, y1~, color~, width~) =>
        draw.push(
          @surf.DrawCmd::Path(
            ops=[@surf.PathOp::MoveTo(x0, y0), @surf.PathOp::LineTo(x1, y1)],
            fill=None,
            stroke=Some(@surf.Stroke::new(color, width~)),
          ),
        )
      @spec.MarkCmd::Circle(cx~, cy~, r~, fill~, stroke~, width~) =>
        draw.push(
          @surf.DrawCmd::Circle(
            cx~,
            cy~,
            r~,
            fill=Some(@surf.Fill::Solid(fill)),
            stroke=stroke.map(fn(c) { @surf.Stroke::new(c, width~) }),
          ),
        )
      @spec.MarkCmd::Rect(x~, y~, w~, h~, fill~, stroke~, width~) =>
        draw.push(
          @surf.DrawCmd::Rect(
            rect=rect_xywh(x, y, w, h),
            radius=0.0,
            fill=Some(@surf.Fill::Solid(fill)),
            stroke=stroke.map(fn(c) { @surf.Stroke::new(c, width~) }),
          ),
        )
      @spec.MarkCmd::Polygon(points~, fill~, stroke~, width~) =>
        if points.length() >= 3 {
          let ops : Array[@surf.PathOp] = []
          for i in 0..<points.length() {
            let pt = points[i]
            ops.push(
              if i == 0 {
                @surf.PathOp::MoveTo(pt.0, pt.1)
              } else {
                @surf.PathOp::LineTo(pt.0, pt.1)
              },
            )
          }
          ops.push(@surf.PathOp::Close)
          draw.push(
            @surf.DrawCmd::Path(
              ops~,
              fill=Some(@surf.Fill::Solid(fill)),
              stroke=stroke.map(fn(c) { @surf.Stroke::new(c, width~) }),
            ),
          )
        }
      @spec.MarkCmd::Text(x~, y~, text~, color~, size~) =>
        draw.push(
          @surf.DrawCmd::TextRun(
            x~,
            y~,
            text~,
            size~,
            font="sans-serif",
            color~,
            align=@surf.Align::Start,
          ),
        )
    }
  }
}

///|
fn draw_heatmap(
  draw : Array[@surf.DrawCmd],
  s : @spec.Series,
  count : Int32,
  ctx : @spec.MarkContext,
) -> Unit {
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
  let cw = ctx.plot_w / (ctx.x1 - ctx.x0).max(1.0)
  let ch = ctx.plot_h / (ctx.y1 - ctx.y0).max(1.0)
  for i in 0..<count {
    let (cx, cy) = ctx.project(s.xs[i], s.ys[i])
    let norm = (vals[i] - vmin) / vspan
    draw.push(
      @surf.DrawCmd::Rect(
        rect=rect_xywh(cx - cw * 0.5, cy - ch * 0.5, cw, ch),
        radius=0.0,
        fill=Some(@surf.Fill::Solid(pal.sample(norm))),
        stroke=Some(@surf.Stroke::new(ctx.theme.panel, width=1.0)),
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

///|
fn draw_boxplot(
  draw : Array[@surf.DrawCmd],
  s : @spec.Series,
  count : Int32,
  col : @moonrgba.Color,
  ctx : @spec.MarkContext,
) -> Unit {
  let map_x = fn(x : Double) { ctx.project(x, ctx.y0).0 }
  let map_y = fn(y : Double) { ctx.project(ctx.x0, y).1 }
  if count >= 5 && count % 5 == 0 {
    let n_grp = count / 5
    let bw = if n_grp > 1 {
      ctx.plot_w / (n_grp.to_double() + 1.0) * 0.48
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
  }
}
