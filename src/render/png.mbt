// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn push_u32_be(out : Array[Byte], v : UInt32) -> Unit {
  out.push(((v >> 24) & 0xFFU).to_byte())
  out.push(((v >> 16) & 0xFFU).to_byte())
  out.push(((v >> 8) & 0xFFU).to_byte())
  out.push((v & 0xFFU).to_byte())
}

///|
fn crc32(data : Array[Byte]) -> UInt32 {
  let mut c : UInt32 = 0xFFFFFFFFU
  for b in data {
    c = c ^ b.to_uint()
    for _ in 0..<8 {
      c = if (c & 1U) != 0U { 0xEDB88320U ^ (c >> 1) } else { c >> 1 }
    }
  }
  c ^ 0xFFFFFFFFU
}

///|
fn adler32(data : Array[Byte]) -> UInt32 {
  let mut a : UInt32 = 1U
  let mut b : UInt32 = 0U
  for byte in data {
    a = (a + byte.to_uint()) % 65521U
    b = (b + a) % 65521U
  }
  (b << 16) | a
}

///|
fn push_png_chunk(out : Array[Byte], tag : String, data : Array[Byte]) -> Unit {
  push_u32_be(out, data.length().reinterpret_as_uint())
  let typed : Array[Byte] = Array(capacity=4 + data.length())
  for i in 0..<4 {
    typed.push((tag[i].to_int() & 0xFF).to_byte())
  }
  for b in data {
    typed.push(b)
  }
  for b in typed {
    out.push(b)
  }
  push_u32_be(out, crc32(typed))
}

///|
/// Encode a `@spec.PlotSpec` directly to a valid standalone PNG byte buffer.
pub fn to_png(
  plot : @spec.PlotSpec,
  width~ : Int32 = 320,
  height~ : Int32 = 200,
) -> Bytes {
  let w = if width < 1 { 1 } else { width }
  let h = if height < 1 { 1 } else { height }
  let rgba = to_rgba(plot, width=w, height=h)
  let raw : Array[Byte] = Array(capacity=h * (1 + w * 4))
  let row_bytes = w * 4
  for y in 0..<h {
    raw.push(b'\x00')
    let base = y * row_bytes
    for x in 0..<row_bytes {
      raw.push(rgba[base + x])
    }
  }
  let zbuf : Array[Byte] = [b'\x78', b'\x01']
  let mut pos = 0
  let max_blk = 65535
  while pos < raw.length() {
    let rem = raw.length() - pos
    let len = if rem > max_blk { max_blk } else { rem }
    zbuf.push(if pos + len >= raw.length() { b'\x01' } else { b'\x00' })
    let len_u = len.reinterpret_as_uint()
    let nlen_u = len_u ^ 0xFFFFU
    zbuf.push((len_u & 0xFFU).to_byte())
    zbuf.push(((len_u >> 8) & 0xFFU).to_byte())
    zbuf.push((nlen_u & 0xFFU).to_byte())
    zbuf.push(((nlen_u >> 8) & 0xFFU).to_byte())
    for i in 0..<len {
      zbuf.push(raw[pos + i])
    }
    pos = pos + len
  }
  push_u32_be(zbuf, adler32(raw))
  let out : Array[Byte] = [
    b'\x89', b'\x50', b'\x4E', b'\x47', b'\x0D', b'\x0A', b'\x1A', b'\x0A',
  ]
  let ihdr : Array[Byte] = []
  push_u32_be(ihdr, w.reinterpret_as_uint())
  push_u32_be(ihdr, h.reinterpret_as_uint())
  ihdr.push(b'\x08')
  ihdr.push(b'\x06')
  ihdr.push(b'\x00')
  ihdr.push(b'\x00')
  ihdr.push(b'\x00')
  push_png_chunk(out, "IHDR", ihdr)
  push_png_chunk(out, "IDAT", zbuf)
  push_png_chunk(out, "IEND", [])
  Bytes::makei(out.length(), fn(i) { out[i] })
}
