// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// A placed text label bounding box returned by `place_labels`.
#derive(Debug)
pub(all) struct PlacedLabel {
  /// Original anchor X coordinate in pixels.
  anchor_x : Double
  /// Original anchor Y coordinate in pixels.
  anchor_y : Double
  /// Left edge of the resolved label box.
  x : Double
  /// Top edge of the resolved label box.
  y : Double
  /// Estimated label width in pixels.
  w : Double
  /// Estimated label height in pixels.
  h : Double
  /// Label text string.
  text : String
  /// Whether a leader line should be drawn between anchor and label.
  needs_leader : Bool
}

///|
fn clamp_d(v : Double, lo : Double, hi : Double) -> Double {
  if v < lo {
    lo
  } else if v > hi {
    hi
  } else {
    v
  }
}

///|
fn box_overlap_area(a : PlacedLabel, b : PlacedLabel) -> Double {
  let ox = (a.x + a.w).min(b.x + b.w) - a.x.max(b.x)
  let oy = (a.y + a.h).min(b.y + b.h) - a.y.max(b.y)
  if ox > 0.0 && oy > 0.0 {
    ox * oy
  } else {
    0.0
  }
}

///|
/// Place text labels without overlap using 8-direction candidate search, bounded spring
/// repulsion, and hard viewport clamping (inspired by R `ggrepel`).
pub fn place_labels(
  anchors : Array[(Double, Double, String)],
  vp_x0~ : Double = 0.0,
  vp_y0~ : Double = 0.0,
  vp_x1~ : Double = 640.0,
  vp_y1~ : Double = 400.0,
  font_size~ : Double = 10.0,
  pad~ : Double = 4.0,
  max_iters~ : Int32 = 120,
) -> Array[PlacedLabel] {
  let n = anchors.length()
  if n == 0 {
    return []
  }
  let char_w = font_size * 0.62
  let h = font_size + 4.0
  let out : Array[PlacedLabel] = Array(capacity=n)
  let dirs : Array[(Double, Double)] = [
    (1.0, -1.0),
    (1.0, 0.0),
    (1.0, 1.0),
    (0.0, -1.0),
    (0.0, 1.0),
    (-1.0, -1.0),
    (-1.0, 0.0),
    (-1.0, 1.0),
  ]
  for i in 0..<n {
    let (ax, ay, txt) = anchors[i]
    let w = (txt.length().to_double() * char_w).max(12.0)
    let (dx, dy) = dirs[i % dirs.length()]
    let bx = clamp_d(
      ax + dx * (pad + 4.0) - (if dx < 0.0 { w } else { 0.0 }),
      vp_x0,
      (vp_x1 - w).max(vp_x0),
    )
    let by = clamp_d(
      ay + dy * (pad + h * 0.5) - h * 0.5,
      vp_y0,
      (vp_y1 - h).max(vp_y0),
    )
    out.push({
      anchor_x: ax,
      anchor_y: ay,
      x: bx,
      y: by,
      w,
      h,
      text: txt,
      needs_leader: false,
    })
  }
  for _ in 0..<max_iters {
    let mut moved = false
    for i in 0..<n {
      let mut fx = 0.0
      let mut fy = 0.0
      let a = out[i]
      for j in 0..<n {
        if i == j {
          continue
        }
        let b = out[j]
        if box_overlap_area(a, b) > 0.0 {
          let acx = a.x + a.w * 0.5
          let acy = a.y + a.h * 0.5
          let bcx = b.x + b.w * 0.5
          let bcy = b.y + b.h * 0.5
          let dx = acx - bcx
          let dy = acy - bcy
          let push_x = (a.w + b.w) * 0.5 - dx.abs() + 1.0
          let push_y = (a.h + b.h) * 0.5 - dy.abs() + 1.0
          if push_x < push_y {
            fx = fx + (if dx >= 0.0 { push_x * 0.55 } else { -push_x * 0.55 })
          } else {
            fy = fy + (if dy >= 0.0 { push_y * 0.55 } else { -push_y * 0.55 })
          }
          moved = true
        }
      }
      if fx != 0.0 || fy != 0.0 {
        let nx = clamp_d(a.x + fx, vp_x0, (vp_x1 - a.w).max(vp_x0))
        let ny = clamp_d(a.y + fy, vp_y0, (vp_y1 - a.h).max(vp_y0))
        let dist = ((nx - a.anchor_x) * (nx - a.anchor_x) +
        (ny - a.anchor_y) * (ny - a.anchor_y)).sqrt()
        out[i] = {
          anchor_x: a.anchor_x,
          anchor_y: a.anchor_y,
          x: nx,
          y: ny,
          w: a.w,
          h: a.h,
          text: a.text,
          needs_leader: dist > 16.0,
        }
      }
    }
    if !moved {
      break
    }
  }
  out
}

///|
/// Return the sum of pairwise overlap areas across all placed labels (0.0 means collision-free).
pub fn total_label_overlap(labels : Array[PlacedLabel]) -> Double {
  let n = labels.length()
  let mut sum = 0.0
  for i in 0..<n {
    for j = i + 1; j < n; j = j + 1 {
      sum = sum + box_overlap_area(labels[i], labels[j])
    }
  }
  sum
}
