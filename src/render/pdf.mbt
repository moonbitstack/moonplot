// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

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
