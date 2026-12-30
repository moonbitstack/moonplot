// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// 3D scalar volume isosurface extracted via crack-free Marching Tetrahedra
/// with collinear parabolic edge interpolation.
pub(all) struct Isosurface3D {
  title : String
  nx : Int32
  ny : Int32
  nz : Int32
  values : Array[Double]
  level : Double
  x_min : Double
  x_max : Double
  y_min : Double
  y_max : Double
  z_min : Double
  z_max : Double
  theme : @spec.PlotTheme
}

///|
/// Create an `Isosurface3D` specification over a regular `[nx, ny, nz]` grid.
pub fn Isosurface3D::new(
  nx : Int32,
  ny : Int32,
  nz : Int32,
  values : Array[Double],
  level~ : Double = 0.0,
  x_min~ : Double = -1.0,
  x_max~ : Double = 1.0,
  y_min~ : Double = -1.0,
  y_max~ : Double = 1.0,
  z_min~ : Double = -1.0,
  z_max~ : Double = 1.0,
  title~ : String = "Isosurface 3D",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> Isosurface3D {
  {
    title,
    nx,
    ny,
    nz,
    values,
    level,
    x_min,
    x_max,
    y_min,
    y_max,
    z_min,
    z_max,
    theme,
  }
}

///|
/// Create an `Isosurface3D` from a 3-D `[nx, ny, nz]` `@moonvec.NDArray`.
pub fn Isosurface3D::from_ndarray(
  volume : @moonvec.NDArray,
  level~ : Double = 0.0,
  x_min~ : Double = -1.0,
  x_max~ : Double = 1.0,
  y_min~ : Double = -1.0,
  y_max~ : Double = 1.0,
  z_min~ : Double = -1.0,
  z_max~ : Double = 1.0,
  title~ : String = "Isosurface 3D",
  theme~ : @spec.PlotTheme = @spec.PlotTheme::dark(),
) -> Isosurface3D raise @moonvec.Refused {
  if volume.ndim() != 3 {
    raise @moonvec.Refused::Domain(
      message="Isosurface3D::from_ndarray expects 3-D [nx, ny, nz] array",
    )
  }
  let shape = volume.shape()
  Isosurface3D::new(
    shape[0],
    shape[1],
    shape[2],
    volume.to_doubles(),
    level~,
    x_min~,
    x_max~,
    y_min~,
    y_max~,
    z_min~,
    z_max~,
    title~,
    theme~,
  )
}

///|
fn Isosurface3D::at(
  self : Isosurface3D,
  i : Int32,
  j : Int32,
  k : Int32,
) -> Double {
  let idx = (i * self.ny + j) * self.nz + k
  if idx >= 0 && idx < self.values.length() {
    self.values[idx]
  } else {
    0.0
  }
}

///|
fn Isosurface3D::pos(
  self : Isosurface3D,
  i : Int32,
  j : Int32,
  k : Int32,
) -> (Double, Double, Double) {
  let fx = if self.nx > 1 {
    i.to_double() / (self.nx - 1).to_double()
  } else {
    0.0
  }
  let fy = if self.ny > 1 {
    j.to_double() / (self.ny - 1).to_double()
  } else {
    0.0
  }
  let fz = if self.nz > 1 {
    k.to_double() / (self.nz - 1).to_double()
  } else {
    0.0
  }
  (
    self.x_min + fx * (self.x_max - self.x_min),
    self.y_min + fy * (self.y_max - self.y_min),
    self.z_min + fz * (self.z_max - self.z_min),
  )
}

///|
fn solve_edge_t(
  v0 : Double,
  v1 : Double,
  level : Double,
  v2_opt : (Double, Double)?,
) -> Double {
  let lin = if (v1 - v0).abs() > 1.0e-15 {
    (level - v0) / (v1 - v0)
  } else {
    0.5
  }
  let fallback = if lin < 0.0 { 0.0 } else if lin > 1.0 { 1.0 } else { lin }
  match v2_opt {
    None => fallback
    Some((s, v2)) => {
      let denom = s * (s - 1.0)
      if denom.abs() < 1.0e-12 {
        return fallback
      }
      let a = (v2 - v0 - s * (v1 - v0)) / denom
      let b = v1 - v0 - a
      let c = v0 - level
      if a.abs() < 1.0e-12 {
        return fallback
      }
      let disc = b * b - 4.0 * a * c
      if disc < 0.0 {
        return fallback
      }
      let sd = disc.sqrt()
      let r1 = (-b - sd) / (2.0 * a)
      let r2 = (-b + sd) / (2.0 * a)
      let ok1 = r1 >= -1.0e-7 && r1 <= 1.0 + 1.0e-7
      let ok2 = r2 >= -1.0e-7 && r2 <= 1.0 + 1.0e-7
      let picked = if ok1 && ok2 {
        if (r1 - fallback).abs() <= (r2 - fallback).abs() {
          r1
        } else {
          r2
        }
      } else if ok1 {
        r1
      } else if ok2 {
        r2
      } else {
        fallback
      }
      if picked < 0.0 {
        0.0
      } else if picked > 1.0 {
        1.0
      } else {
        picked
      }
    }
  }
}

///|
fn Isosurface3D::edge_vertex(
  self : Isosurface3D,
  a : (Int32, Int32, Int32),
  b : (Int32, Int32, Int32),
) -> (Double, Double, Double) {
  let v0 = self.at(a.0, a.1, a.2)
  let v1 = self.at(b.0, b.1, b.2)
  let di = b.0 - a.0
  let dj = b.1 - a.1
  let dk = b.2 - a.2
  let i2 = a.0 - di
  let j2 = a.1 - dj
  let k2 = a.2 - dk
  let i3 = b.0 + di
  let j3 = b.1 + dj
  let k3 = b.2 + dk
  let v2_opt : (Double, Double)? = if i2 >= 0 &&
    i2 < self.nx &&
    j2 >= 0 &&
    j2 < self.ny &&
    k2 >= 0 &&
    k2 < self.nz {
    Some((-1.0, self.at(i2, j2, k2)))
  } else if i3 >= 0 &&
    i3 < self.nx &&
    j3 >= 0 &&
    j3 < self.ny &&
    k3 >= 0 &&
    k3 < self.nz {
    Some((2.0, self.at(i3, j3, k3)))
  } else {
    None
  }
  let t = solve_edge_t(v0, v1, self.level, v2_opt)
  let p0 = self.pos(a.0, a.1, a.2)
  let p1 = self.pos(b.0, b.1, b.2)
  (p0.0 + t * (p1.0 - p0.0), p0.1 + t * (p1.1 - p0.1), p0.2 + t * (p1.2 - p0.2))
}

///|
/// Extract a triangle mesh using 6-tetrahedra decomposition per voxel cube.
pub fn Isosurface3D::to_mesh(self : Isosurface3D) -> @scene.Mesh {
  if self.nx < 2 || self.ny < 2 || self.nz < 2 {
    return @scene.Mesh::new([], [])
  }
  let vertices : Array[@scene.Vertex3D] = []
  let indices : Array[UInt16] = []
  let push_tri = fn(
    p0 : (Double, Double, Double),
    p1 : (Double, Double, Double),
    p2 : (Double, Double, Double),
  ) {
    let base = vertices.length()
    if base + 3 > 65535 {
      return
    }
    let ux = p1.0 - p0.0
    let uy = p1.1 - p0.1
    let uz = p1.2 - p0.2
    let vx = p2.0 - p0.0
    let vy = p2.1 - p0.1
    let vz = p2.2 - p0.2
    let n = @moonmath.Vec3::new(
      Float::from_double(uy * vz - uz * vy),
      Float::from_double(uz * vx - ux * vz),
      Float::from_double(ux * vy - uy * vx),
    ).normalize()
    for p in [p0, p1, p2] {
      vertices.push(
        @scene.Vertex3D::new(
          @moonmath.Vec3::new(
            Float::from_double(p.0),
            Float::from_double(p.1),
            Float::from_double(p.2),
          ),
          n,
          @moonmath.Vec2::new(0.0, 0.0),
        ),
      )
    }
    indices.push(base.to_uint16())
    indices.push((base + 1).to_uint16())
    indices.push((base + 2).to_uint16())
  }
  let emit_tet = fn(
    t0 : (Int32, Int32, Int32),
    t1 : (Int32, Int32, Int32),
    t2 : (Int32, Int32, Int32),
    t3 : (Int32, Int32, Int32),
  ) {
    let pts = [t0, t1, t2, t3]
    let ins : Array[(Int32, Int32, Int32)] = []
    let outs : Array[(Int32, Int32, Int32)] = []
    for p in pts {
      if self.at(p.0, p.1, p.2) < self.level {
        ins.push(p)
      } else {
        outs.push(p)
      }
    }
    match ins.length() {
      1 => {
        let a = self.edge_vertex(ins[0], outs[0])
        let b = self.edge_vertex(ins[0], outs[1])
        let c = self.edge_vertex(ins[0], outs[2])
        push_tri(a, b, c)
      }
      3 => {
        let a = self.edge_vertex(outs[0], ins[0])
        let b = self.edge_vertex(outs[0], ins[1])
        let c = self.edge_vertex(outs[0], ins[2])
        push_tri(a, c, b)
      }
      2 => {
        let a = self.edge_vertex(ins[0], outs[0])
        let b = self.edge_vertex(ins[0], outs[1])
        let c = self.edge_vertex(ins[1], outs[0])
        let d = self.edge_vertex(ins[1], outs[1])
        push_tri(a, b, c)
        push_tri(b, d, c)
      }
      _ => ()
    }
  }
  for i in 0..<(self.nx - 1) {
    for j in 0..<(self.ny - 1) {
      for k in 0..<(self.nz - 1) {
        let c000 = (i, j, k)
        let c100 = (i + 1, j, k)
        let c010 = (i, j + 1, k)
        let c110 = (i + 1, j + 1, k)
        let c001 = (i, j, k + 1)
        let c101 = (i + 1, j, k + 1)
        let c011 = (i, j + 1, k + 1)
        let c111 = (i + 1, j + 1, k + 1)
        emit_tet(c000, c100, c110, c111)
        emit_tet(c000, c110, c010, c111)
        emit_tet(c000, c010, c011, c111)
        emit_tet(c000, c011, c001, c111)
        emit_tet(c000, c001, c101, c111)
        emit_tet(c000, c101, c100, c111)
      }
    }
  }
  @scene.Mesh::new(vertices, indices)
}

///|
/// Build a `moon3d` `Scene` containing this isosurface mesh.
pub fn Isosurface3D::to_scene(
  self : Isosurface3D,
  material_name~ : String = "iso",
) -> @scene.Scene {
  let scene = @scene.Scene::new()
  scene.materials.register(
    material_name,
    @material.PbrMaterial::new(
      albedo=self.theme.palette[0],
      metallic=0.1,
      roughness=0.38,
    ),
  )
  ignore(scene.add_node("isosurface", mesh=self.to_mesh(), material_name~))
  scene
}

///|
/// Export this isosurface as a `moonsurf.Pass3D`.
pub fn Isosurface3D::to_pass3d(
  self : Isosurface3D,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
  camera? : @camera.Camera,
) -> @surf.Pass3D {
  let box_w = if width > 48.0 { width - 48.0 } else { width }
  let box_h = if height > 48.0 { height - 48.0 } else { height }
  let box = @moonmath.Rect::new(
    @moonmath.Vec2::new(24.0, 24.0),
    @moonmath.Vec2::new(Float::from_double(box_w), Float::from_double(box_h)),
  )
  let aspect = Float::from_double(if box_h > 0.0 { box_w / box_h } else { 1.6 })
  let cam = camera.unwrap_or(
    @camera.Camera::new(
      position=@moonmath.Vec3::new(2.4, 1.8, 2.4),
      target=@moonmath.Vec3::new(0.0, 0.0, 0.0),
      aspect~,
    ),
  )
  self
  .to_scene()
  .to_pass3d(
    "isosurface3d",
    box,
    cam,
    clear_color=self.theme.background,
    scene_tag="moonplot/isosurface3d",
  )
}

///|
/// Render this isosurface into a `moonsurf.Frame`.
pub fn Isosurface3D::to_frame(
  self : Isosurface3D,
  width~ : Double = 640.0,
  height~ : Double = 400.0,
) -> @surf.Frame {
  @surf.Frame::new(
    @surf.Viewport::new(width, height),
    background=self.theme.background,
    title=self.title,
    draw=[],
    passes_3d=[self.to_pass3d(width~, height~)],
  )
}
