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
