// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn xml_escape(s : String) -> String {
  let out = StringBuilder()
  for ch in s {
    match ch {
      '&' => out.write_string("&amp;")
      '<' => out.write_string("&lt;")
      '>' => out.write_string("&gt;")
      '"' => out.write_string("&quot;")
      c => out.write_char(c)
    }
  }
  out.to_string()
}

///|
fn inject_aria(raw_svg : String, title : String, desc : String) -> String {
  let aria_label = if title.is_empty() {
    "Data visualization chart"
  } else {
    xml_escape(title)
  }
  let meta = "<title>\{aria_label}</title><desc>\{xml_escape(desc)}</desc>"
  match raw_svg.find("<svg ") {
    Some(_) => {
      let with_role = raw_svg.replace(
        old="<svg ",
        new="<svg role=\"graphics-document\" aria-label=\"\{aria_label}\" ",
      )
      match with_role.find(">") {
        Some(idx) => {
          let head = with_role[0:idx + 1].to_owned()
          let tail = with_role[idx + 1:].to_owned()
          "\{head}\{meta}\{tail}"
        }
        None => with_role
      }
    }
    None => raw_svg
  }
}

///|
/// Render a `@spec.PlotSpec` directly to a WAI-ARIA accessible SVG string via `moonsurf/svg`.
pub fn to_svg(
  plot : @spec.PlotSpec,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
) -> String {
  let raw = @svg.render(render_frame(plot, width~, height~))
  let desc = "\{plot.series.length()} data series; x: \{plot.x_label}; y: \{plot.y_label}"
  inject_aria(raw, plot.title, desc)
}

///|
/// Render a `@grammar.ChartGrid` directly to a WAI-ARIA accessible SVG string via `moonsurf/svg`.
pub fn grid_to_svg(
  grid : @grammar.ChartGrid,
  width~ : Double = 960.0,
  height~ : Double = 560.0,
) -> String {
  let raw = @svg.render(render_grid_frame(grid, width~, height~))
  let desc = "\{grid.rows}x\{grid.cols} chart grid with \{grid.panels.length()} panels"
  inject_aria(raw, grid.title, desc)
}
