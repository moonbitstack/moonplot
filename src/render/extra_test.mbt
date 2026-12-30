// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
struct SmithMark {
  id : String
}

///|
impl @spec.MarkRenderer for SmithMark with fn mark_id(self) {
  self.id
}

///|
impl @spec.MarkRenderer for SmithMark with fn render_mark(
  _self,
  series,
  ctx,
  color,
) {
  let cmds : Array[@spec.MarkCmd] = []
  let n = if series.xs.length() < series.ys.length() {
    series.xs.length()
  } else {
    series.ys.length()
  }
  for i in 0..<n {
    let (px, py) = ctx.project(series.xs[i], series.ys[i])
    cmds.push(
      @spec.MarkCmd::Circle(
        cx=px,
        cy=py,
        r=5.0,
        fill=color,
        stroke=None,
        width=1.0,
      ),
    )
  }
  cmds
}

///|
test "custom MarkRenderer flows through svg, pdf, and tty" {
  let p = @grammar.Plot::new()
    .title("Smith Chart Custom Mark")
    .x_label("Re(Gamma)")
    .y_label("Im(Gamma)")
    .layer_custom(SmithMark::{ id: "smith", }, [0.0, 0.5, -0.3], [
      0.0, 0.4, -0.2,
    ])
  let svg = @render.to_svg(p.spec(), width=400.0, height=300.0)
  assert_true(svg.contains("role=\"graphics-document\""))
  assert_true(svg.contains("<title>Smith Chart Custom Mark</title>"))
  assert_true(svg.contains("<desc>"))
  assert_true(svg.contains("<circle"))
  let pdf = @render.to_pdf(p.spec(), width=400.0, height=300.0)
  assert_true(pdf.length() > 100)
  let tty = @render.to_tty(p.spec(), cols=40, rows=12)
  assert_true(tty.length() > 0)
}

///|
test "to_tty_sextant emits Unicode sextant blocks" {
  let p = @grammar.Plot::new()
    .title("Trend")
    .geom_line([0.0, 1.0, 2.0, 3.0], [0.0, 1.0, 0.5, 2.0])
  let out = @render.to_tty_sextant(p.spec(), cols=24, rows=8)
  assert_true(out.contains("Trend"))
  assert_true(out.length() > 20)
  assert_eq(@render.sextant_char(0), ' ')
  assert_eq(@render.sextant_char(0x3F), '\u{2588}')
}

///|
test "place_labels resolves dense overlapping anchors with zero overlap" {
  let anchors : Array[(Double, Double, String)] = []
  for i in 0..<18 {
    anchors.push(
      (
        200.0 + (i % 3).to_double() * 2.0,
        150.0 + (i / 3).to_double() * 2.0,
        "L\{i}",
      ),
    )
  }
  let placed = @render.place_labels(
    anchors,
    vp_x0=0.0,
    vp_y0=0.0,
    vp_x1=640.0,
    vp_y1=400.0,
    max_iters=200,
  )
  assert_eq(placed.length(), 18)
  assert_true(@render.total_label_overlap(placed) < 1.0e-6)
  for lb in placed {
    assert_true(lb.x >= 0.0 && lb.y >= 0.0)
    assert_true(lb.x + lb.w <= 640.0 + 1.0e-6)
    assert_true(lb.y + lb.h <= 400.0 + 1.0e-6)
  }
}

///|
test "geom_text_repel renders through place_labels to SVG" {
  let p = @grammar.Plot::new()
    .title("Repel")
    .geom_text_repel([1.0, 1.0, 1.0], [2.0, 2.0, 2.0], ["A", "B", "C"])
  let svg = @render.to_svg(p.spec(), width=400.0, height=300.0)
  assert_true(svg.contains("role=\"graphics-document\""))
  assert_true(svg.contains(">A<"))
  assert_true(svg.contains(">B<"))
  assert_true(svg.contains(">C<"))
}
