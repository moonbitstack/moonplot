// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
pub fn viewport_dimensions_positive(
  dim : Int32,
) -> Int32 where {
  proof_require: dim >= -10000 && dim <= 100000,
  proof_ensure: res => res >= 1,
} {
  if dim < 1 {
    1
  } else {
    dim
  }
}

///|
pub fn axis_tick_count_bounded(
  ticks : Int32,
  max_ticks : Int32,
) -> Int32 where {
  proof_require: max_ticks >= 2 &&
  max_ticks <= 256 &&
  ticks >= 0 &&
  ticks <= 1000,
  proof_ensure: res => res >= 2 && res <= max_ticks,
} {
  if ticks < 2 {
    2
  } else if ticks > max_ticks {
    max_ticks
  } else {
    ticks
  }
}

///|
pub fn facet_grid_cell_capacity(
  rows : Int32,
  cols : Int32,
  n_facets : Int32,
) -> Bool where {
  proof_require: rows > 0 &&
  cols > 0 &&
  rows <= 64 &&
  cols <= 64 &&
  n_facets >= 0 &&
  n_facets <= rows * cols,
  proof_ensure: res => res,
} {
  rows * cols >= n_facets
}

///|
pub fn channel_clamp_in_unit_range(
  ch : Int32,
) -> Int32 where {
  proof_require: ch >= -1024 && ch <= 1024,
  proof_ensure: res => res >= 0 && res <= 255,
} {
  if ch < 0 {
    0
  } else if ch > 255 {
    255
  } else {
    ch
  }
}

///|
pub fn extended_tick_target_bounded(
  count : Int32,
) -> Int32 where {
  proof_require: count >= -100 && count <= 1000,
  proof_ensure: res => res >= 2 && res <= 24,
} {
  if count < 2 {
    2
  } else if count > 24 {
    24
  } else {
    count
  }
}

///|
pub fn scale_domain_ordered(
  lo : Int32,
  hi : Int32,
) -> Bool where {
  proof_require: lo >= -100000 && lo <= 100000 && hi >= -100000 && hi <= 100000,
  proof_ensure: res => res,
} {
  let a = if lo <= hi { lo } else { hi }
  let b = if lo <= hi { hi } else { lo }
  a <= b
}

///|
pub fn treemap_area_conserved_int(
  w1 : Int32,
  w2 : Int32,
  total : Int32,
) -> Bool where {
  proof_require: w1 >= 0 &&
  w2 >= 0 &&
  w1 <= 10000 &&
  w2 <= 10000 &&
  total == w1 + w2,
  proof_ensure: res => res,
} {
  w1 + w2 == total
}

///|
pub fn label_box_clamped_in_viewport(
  x : Int32,
  w : Int32,
  vp_x0 : Int32,
  vp_x1 : Int32,
) -> Int32 where {
  proof_require: vp_x0 >= 0 &&
  vp_x1 > vp_x0 &&
  vp_x1 <= 10000 &&
  w >= 0 &&
  w <= vp_x1 - vp_x0 &&
  x >= -10000 &&
  x <= 20000,
  proof_ensure: res => res >= vp_x0 && res + w <= vp_x1,
} {
  let hi = vp_x1 - w
  if x < vp_x0 {
    vp_x0
  } else if x > hi {
    hi
  } else {
    x
  }
}

///|
pub fn lasso_bbox_prune_sound(
  px : Int32,
  min_x : Int32,
  max_x : Int32,
) -> Bool where {
  proof_require: min_x <= max_x &&
  px >= min_x &&
  px <= max_x &&
  min_x >= -100000 &&
  max_x <= 100000,
  proof_ensure: res => res,
} {
  !(px < min_x || px > max_x)
}

///|
pub fn knob_override_idempotent(
  base : Int32,
  override_val : Int32,
  has_override : Bool,
) -> Bool where {
  proof_require: base >= -10000 &&
  base <= 10000 &&
  override_val >= -10000 &&
  override_val <= 10000,
  proof_ensure: res => res,
} {
  let once = if has_override { override_val } else { base }
  let twice = if has_override { override_val } else { once }
  once == twice
}

///|
pub fn sextant_mask_bounded(
  mask : Int32,
) -> Int32 where {
  proof_require: mask >= -1000 && mask <= 1000,
  proof_ensure: res => res >= 0 && res <= 63,
} {
  if mask < 0 {
    0
  } else if mask > 63 {
    63
  } else {
    mask
  }
}

///|
pub fn span_duration_nonneg(
  duration : Int32,
) -> Int32 where {
  proof_require: duration >= -100000 && duration <= 100000,
  proof_ensure: res => res >= 0,
} {
  if duration > 0 {
    duration
  } else {
    0
  }
}
