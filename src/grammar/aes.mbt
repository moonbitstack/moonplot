// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Marker shape vocabulary for scatter and legend entries.
#derive(Eq, Debug)
pub(all) enum PointShape {
  Circle
  Square
  Triangle
  Diamond
  Cross
}

///|
/// Aesthetic channel mapping from `DataFrame` columns onto plot encodings.
#derive(Debug)
pub(all) struct Aes {
  x : String
  y : String
  ymin : String?
  ymax : String?
  color : String?
  fill : String?
  size : String?
  shape : String?
  alpha : String?
  group : String?
  label : String?
}

///|
/// Construct an `Aes` mapping with required `x`/`y` columns and optional visual channels.
pub fn Aes::new(
  x : String,
  y : String,
  ymin? : String,
  ymax? : String,
  color? : String,
  fill? : String,
  size? : String,
  shape? : String,
  alpha? : String,
  group? : String,
  label? : String,
) -> Aes {
  { x, y, ymin, ymax, color, fill, size, shape, alpha, group, label, }
}

///|
/// Legend entry produced from a plot's series list.
#derive(Debug)
pub(all) struct LegendEntry {
  label : String
  color : @moonrgba.Color
  shape : PointShape
}

///|
fn shape_at(idx : Int32) -> PointShape {
  match idx % 5 {
    0 => PointShape::Circle
    1 => PointShape::Square
    2 => PointShape::Triangle
    3 => PointShape::Diamond
    _ => PointShape::Cross
  }
}

///|
/// Map a `DataFrame` using multi-channel `Aes`, grouping automatically by `group`, `color`, or `fill`.
pub fn Plot::from_df_aes(
  self : Plot,
  df : @col.DataFrame,
  aes : Aes,
  kind~ : @spec.GeomKind = @spec.GeomKind::Line,
  palette~ : @spec.ColorPalette = @spec.ColorPalette::Tab10,
) -> Plot raise @col.Refused {
  let sx = df.column(aes.x)
  let sy = df.column(aes.y)
  let s_ymin = match aes.ymin {
    Some(c) => Some(df.column(c))
    None => None
  }
  let s_ymax = match aes.ymax {
    Some(c) => Some(df.column(c))
    None => None
  }
  let key_col_name : String? = match aes.group {
    Some(g) => Some(g)
    None =>
      match aes.color {
        Some(c) => Some(c)
        None => aes.fill
      }
  }
  let s_key = match key_col_name {
    Some(k) => Some(df.column(k))
    None => None
  }
  let s_size = match aes.size {
    Some(c) => Some(df.column(c))
    None => None
  }
  let s_alpha = match aes.alpha {
    Some(c) => Some(df.column(c))
    None => None
  }
  let s_label = match aes.label {
    Some(c) => Some(df.column(c))
    None => None
  }
  match aes.shape {
    Some(c) => ignore(df.column(c))
    None => ()
  }
  let n = df.height()
  let order : Array[String] = []
  let idx_of : Map[String, Int32] = Map([])
  let g_xs : Array[Array[Double]] = []
  let g_ys : Array[Array[Double]] = []
  let g_ymin : Array[Array[Double]] = []
  let g_ymax : Array[Array[Double]] = []
  let g_labels : Array[Array[String]] = []
  let g_size_sum : Array[Double] = []
  let g_size_cnt : Array[Int32] = []
  let g_alpha_sum : Array[Double] = []
  let g_alpha_cnt : Array[Int32] = []
  for i in 0..<n {
    match scalar_num(sy.get(i)) {
      None => ()
      Some(yv) => {
        let key = match s_key {
          Some(kc) => kc.get(i).to_display()
          None => aes.y
        }
        let gi = match idx_of.get(key) {
          Some(existing) => existing
          None => {
            let next = order.length()
            order.push(key)
            idx_of.set(key, next)
            g_xs.push([])
            g_ys.push([])
            g_ymin.push([])
            g_ymax.push([])
            g_labels.push([])
            g_size_sum.push(0.0)
            g_size_cnt.push(0)
            g_alpha_sum.push(0.0)
            g_alpha_cnt.push(0)
            next
          }
        }
        match scalar_num(sx.get(i)) {
          Some(xv) => g_xs[gi].push(xv)
          None => {
            g_xs[gi].push(g_xs[gi].length().to_double())
            if s_label is None {
              g_labels[gi].push(sx.get(i).to_display())
            }
          }
        }
        g_ys[gi].push(yv)
        match (s_ymin, s_ymax) {
          (Some(lo_c), Some(hi_c)) =>
            match (scalar_num(lo_c.get(i)), scalar_num(hi_c.get(i))) {
              (Some(lo_v), Some(hi_v)) => {
                g_ymin[gi].push(lo_v)
                g_ymax[gi].push(hi_v)
              }
              _ => ()
            }
          _ => ()
        }
        match s_label {
          Some(lc) => g_labels[gi].push(lc.get(i).to_display())
          None => ()
        }
        match s_size {
          Some(sc) =>
            match scalar_num(sc.get(i)) {
              Some(sv) => {
                g_size_sum[gi] = g_size_sum[gi] + sv
                g_size_cnt[gi] = g_size_cnt[gi] + 1
              }
              None => ()
            }
          None => ()
        }
        match s_alpha {
          Some(ac) =>
            match scalar_num(ac.get(i)) {
              Some(av) => {
                g_alpha_sum[gi] = g_alpha_sum[gi] + av
                g_alpha_cnt[gi] = g_alpha_cnt[gi] + 1
              }
              None => ()
            }
          None => ()
        }
      }
    }
  }
  let colors = palette.colors(order.length())
  for gi in 0..<order.length() {
    let base_c = colors[gi]
    let col = if g_alpha_cnt[gi] > 0 {
      let avg_a = g_alpha_sum[gi] / g_alpha_cnt[gi].to_double()
      let clamped_a = if avg_a < 0.05 {
        0.05
      } else if avg_a > 1.0 {
        1.0
      } else {
        avg_a
      }
      base_c.with_alpha(clamped_a)
    } else {
      base_c
    }
    let radius = if g_size_cnt[gi] > 0 {
      let avg_s = g_size_sum[gi] / g_size_cnt[gi].to_double()
      if avg_s > 0.5 {
        avg_s
      } else {
        4.0
      }
    } else {
      4.0
    }
    if !g_ymin[gi].is_empty() && g_ymin[gi].length() == g_ymax[gi].length() {
      ignore(
        self.geom_ribbon(
          g_xs[gi],
          g_ymin[gi],
          g_ymax[gi],
          name="\{order[gi]} band",
          color=col.with_alpha(0.22),
        ),
      )
    }
    ignore(
      self.add_series(
        order[gi],
        kind,
        g_xs[gi],
        g_ys[gi],
        g_labels[gi],
        Some(col),
        2.0,
        radius,
      ),
    )
  }
  if self.x_lbl.is_empty() {
    self.x_lbl = aes.x
  }
  if self.y_lbl.is_empty() {
    self.y_lbl = aes.y
  }
  self
}

///|
/// Derive ordered legend entries matching the plot's series colours and shapes.
pub fn Plot::legend_entries(self : Plot) -> Array[LegendEntry] {
  let out : Array[LegendEntry] = Array(capacity=self.items.length())
  let pal = self.th.palette
  for i in 0..<self.items.length() {
    let s = self.items[i]
    let c = match s.color {
      Some(col) => col
      None => pal[i % pal.length()]
    }
    out.push({ label: s.name, color: c, shape: shape_at(i), })
  }
  out
}
