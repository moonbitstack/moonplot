// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Perceptually uniform scientific and categorical colour palettes.
#derive(Debug)
pub(all) enum ColorPalette {
  Viridis
  Magma
  Inferno
  Plasma
  Cividis
  Turbo
  Coolwarm
  Tab10
  /// Equal-lightness, equal-chroma Oklch hue wheel for `n` distinct categories.
  OklchWheel(Int32)
  Custom(Array[@moonrgba.Color])
}

///|
fn rgb(r : Int32, g : Int32, b : Int32) -> @moonrgba.Color {
  @moonrgba.Color::rgb(r, g, b)
}

///|
fn viridis_stops() -> Array[@moonrgba.Color] {
  [
    rgb(68, 1, 84),
    rgb(59, 82, 139),
    rgb(33, 145, 140),
    rgb(94, 201, 98),
    rgb(253, 231, 37),
  ]
}

///|
fn magma_stops() -> Array[@moonrgba.Color] {
  [
    rgb(0, 0, 4),
    rgb(81, 18, 124),
    rgb(183, 55, 121),
    rgb(252, 137, 97),
    rgb(252, 253, 191),
  ]
}

///|
fn inferno_stops() -> Array[@moonrgba.Color] {
  [
    rgb(0, 0, 4),
    rgb(87, 16, 110),
    rgb(188, 55, 84),
    rgb(249, 142, 9),
    rgb(252, 255, 164),
  ]
}

///|
fn plasma_stops() -> Array[@moonrgba.Color] {
  [
    rgb(13, 8, 135),
    rgb(126, 3, 168),
    rgb(204, 71, 120),
    rgb(248, 149, 64),
    rgb(240, 249, 33),
  ]
}

///|
fn cividis_stops() -> Array[@moonrgba.Color] {
  [
    rgb(0, 32, 77),
    rgb(65, 77, 107),
    rgb(124, 123, 120),
    rgb(188, 175, 111),
    rgb(255, 234, 70),
  ]
}

///|
fn turbo_stops() -> Array[@moonrgba.Color] {
  [
    rgb(48, 18, 59),
    rgb(62, 155, 254),
    rgb(24, 215, 203),
    rgb(164, 252, 60),
    rgb(251, 128, 34),
    rgb(122, 4, 3),
  ]
}

///|
fn coolwarm_stops() -> Array[@moonrgba.Color] {
  [
    rgb(59, 76, 192),
    rgb(141, 176, 254),
    rgb(221, 221, 221),
    rgb(244, 152, 122),
    rgb(180, 4, 38),
  ]
}

///|
fn tab10_stops() -> Array[@moonrgba.Color] {
  [
    rgb(31, 119, 180),
    rgb(255, 127, 14),
    rgb(44, 160, 44),
    rgb(214, 39, 40),
    rgb(148, 103, 189),
    rgb(140, 86, 75),
    rgb(227, 119, 194),
    rgb(127, 127, 127),
    rgb(188, 189, 34),
    rgb(23, 190, 207),
  ]
}

///|
/// Generate `n` perceptually uniform categorical colours around the `Oklch` hue wheel.
pub fn oklch_wheel(
  n : Int32,
  lightness~ : Double = 0.68,
  chroma~ : Double = 0.14,
  start_hue~ : Double = 25.0,
) -> Array[@moonrgba.Color] {
  let count = if n < 1 { 1 } else { n }
  let out : Array[@moonrgba.Color] = Array(capacity=count)
  let step = 360.0 / count.to_double()
  for i in 0..<count {
    let hue = (start_hue + i.to_double() * step) % 360.0
    let c = @moonrgba.Color::oklch(lightness, chroma, hue).to_srgb().to_gamut()
    out.push(c)
  }
  out
}

///|
/// Return the anchor stops defining a palette.
pub fn ColorPalette::anchors(self : ColorPalette) -> Array[@moonrgba.Color] {
  match self {
    Viridis => viridis_stops()
    Magma => magma_stops()
    Inferno => inferno_stops()
    Plasma => plasma_stops()
    Cividis => cividis_stops()
    Turbo => turbo_stops()
    Coolwarm => coolwarm_stops()
    Tab10 => tab10_stops()
    OklchWheel(n) => oklch_wheel(n)
    Custom(cs) => if cs.is_empty() { viridis_stops() } else { cs }
  }
}

///|
/// Check whether this palette is generally safe for colour-vision deficiency (deuteranopia/protanopia).
pub fn ColorPalette::is_cvd_safe(self : ColorPalette) -> Bool {
  match self {
    Viridis | Magma | Inferno | Plasma | Cividis | Coolwarm => true
    Turbo | Tab10 => false
    OklchWheel(n) => n <= 6
    Custom(_) => false
  }
}

///|
/// Sample a continuous colour at normalised position `t` in `[0, 1]` via Oklab mixing.
pub fn ColorPalette::sample(self : ColorPalette, t : Double) -> @moonrgba.Color {
  let stops = self.anchors()
  let n = stops.length()
  if n == 1 {
    return stops[0]
  }
  let clamped = if t <= 0.0 { 0.0 } else if t >= 1.0 { 1.0 } else { t }
  match self {
    Tab10 | OklchWheel(_) => {
      let idx = (clamped * (n - 1).to_double()).round().to_int()
      stops[idx % n]
    }
    _ => {
      let pos = clamped * (n - 1).to_double()
      let i0 = pos.floor().to_int()
      let idx0 = if i0 >= n - 1 { n - 2 } else { i0 }
      let frac = pos - idx0.to_double()
      @moonrgba.Color::mix(
        stops[idx0],
        stops[idx0 + 1],
        space=@moonrgba.Space::Oklab,
        weight=1.0 - frac,
      )
      .to_srgb()
      .to_gamut()
    }
  }
}

///|
/// Generate `n` evenly spaced colours from this palette.
pub fn ColorPalette::colors(
  self : ColorPalette,
  n : Int32,
) -> Array[@moonrgba.Color] {
  let count = if n < 1 { 1 } else { n }
  let out : Array[@moonrgba.Color] = Array(capacity=count)
  match self {
    Tab10 => {
      let stops = tab10_stops()
      for i in 0..<count {
        out.push(stops[i % stops.length()])
      }
    }
    OklchWheel(_) => return oklch_wheel(count)
    _ =>
      if count == 1 {
        out.push(self.sample(0.5))
      } else {
        for i in 0..<count {
          let t = i.to_double() / (count - 1).to_double()
          out.push(self.sample(t))
        }
      }
  }
  out
}

///|
/// Continuous colour bar legend specification.
#derive(Debug)
pub(all) struct Colorbar {
  title : String
  min_val : Double
  max_val : Double
  palette : ColorPalette
  steps : Int32
}

///|
/// Create a `Colorbar` spanning `[min_val, max_val]`.
pub fn Colorbar::new(
  min_val : Double,
  max_val : Double,
  title~ : String = "",
  palette~ : ColorPalette = ColorPalette::Viridis,
  steps~ : Int32 = 16,
) -> Colorbar {
  let n = if steps < 2 { 2 } else { steps }
  { title, min_val, max_val, palette, steps: n, }
}

///|
/// Produce `(value, color)` gradient stops across the colour bar range.
pub fn Colorbar::stops(self : Colorbar) -> Array[(Double, @moonrgba.Color)] {
  let n = if self.steps < 2 { 2 } else { self.steps }
  let span = self.max_val - self.min_val
  let out : Array[(Double, @moonrgba.Color)] = Array(capacity=n)
  for i in 0..<n {
    let t = i.to_double() / (n - 1).to_double()
    out.push((self.min_val + span * t, self.palette.sample(t)))
  }
  out
}
