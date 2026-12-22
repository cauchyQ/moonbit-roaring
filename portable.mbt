///|
/// Use the unsigned writer without expanding the individual members.
pub fn RoaringBitmap::serialize_portable(self : RoaringBitmap) -> Bytes {
  let bitmap = UInt32Bitmap::new()
  for b in self.blocks {
    bitmap.shards[b.key / 16384].blocks.push({
      key: b.key % 16384,
      container: b.container,
    })
  }
  bitmap.serialize_portable().unwrap()
}

///|
pub fn decode_portable(bytes : Bytes) -> Result[RoaringBitmap, String] {
  let bitmap = match decode_portable_uint32(bytes) {
    Err(e) => return Err(e)
    Ok(v) => v
  }
  let blocks : Array[RoaringBlock] = []
  let mut total = 0L
  for i, shard in bitmap.shards {
    for b in shard.blocks {
      if i >= 2 {
        return Err("outside signed bitmap range")
      }
      total += b.container.cardinality().to_int64()
      if total > 2147483647L {
        return Err("cardinality exceeds signed bitmap range")
      }
      blocks.push({ key: i * 16384 + b.key, container: b.container, })
    }
  }
  Ok({ blocks, })
}

///|
fn portable16(data : Bytes, i : Int32) -> Int32 {
  data[i].to_int() | (data[i + 1].to_int() << 8)
}

///|
fn portable32(data : Bytes, i : Int32) -> Int32 {
  portable16(data, i) | (portable16(data, i + 2) << 16)
}

///|
/// Decode one complete record. Check extents before indexing or allocating.
pub fn decode_portable_uint32(data : Bytes) -> Result[UInt32Bitmap, String] {
  let len = data.length()
  if len < 4 {
    return Err("short cookie")
  }
  let cookie = portable32(data, 0)
  let runs = (cookie & 65535) == 12347
  let n = if runs {
    ((cookie >> 16) & 65535) + 1
  } else {
    if cookie != 12346 || len < 8 {
      return Err("invalid header")
    }
    portable32(data, 4)
  }
  if n < 0 || n > 65536 {
    return Err("invalid container count")
  }
  let headers = if runs { 4 + (n + 7) / 8 } else { 8 }
  let offsets = headers + 4 * n
  let indexed = !runs || n >= 4
  let mut pos = if indexed { offsets + 4 * n } else { offsets }
  if pos > len {
    return Err("truncated directory")
  }
  let bitmap = UInt32Bitmap::new()
  let mut last = -1
  for i in 0..<n {
    let key = portable16(data, headers + i * 4)
    let count = 1 + portable16(data, headers + i * 4 + 2)
    if key <= last {
      return Err("unordered container keys")
    }
    last = key
    if indexed && portable32(data, offsets + i * 4) != pos {
      return Err("invalid container offset")
    }
    let container : Container = if runs &&
      (data[4 + i / 8].to_int() & (1 << (i % 8))) != 0 {
      if len - pos < 2 {
        return Err("missing run count")
      }
      let size = portable16(data, pos)
      pos += 2
      if size == 0 || size > count || len - pos < size * 4 {
        return Err("invalid run count")
      }
      let intervals : Array[Run] = []
      let mut previous = -1
      let mut actual = 0
      for _ in 0..<size {
        let start = portable16(data, pos)
        let end = start + portable16(data, pos + 2)
        if start <= previous || end > 65535 {
          return Err("invalid run")
        }
        intervals.push({ start, end, })
        previous = end
        actual += end - start + 1
        pos += 4
      }
      if actual != count {
        return Err("run cardinality mismatch")
      }
      RunContainer(intervals, count)
    } else if count <= 4096 {
      if len - pos < count * 2 {
        return Err("truncated array")
      }
      let lows = []
      let mut previous = -1
      for _ in 0..<count {
        let value = portable16(data, pos)
        if value <= previous {
          return Err("unordered array")
        }
        previous = value
        lows.push(value)
        pos += 2
      }
      ArrayContainer(lows)
    } else {
      if len - pos < 8192 {
        return Err("truncated bitmap")
      }
      let words = []
      let mut actual = 0
      for _ in 0..<2048 {
        let word = portable32(data, pos)
        words.push(word)
        actual += word.popcnt()
        pos += 4
      }
      if actual != count {
        return Err("bitmap cardinality mismatch")
      }
      BitmapContainer(words, count)
    }
    bitmap.shards[key / 16384].blocks.push({ key: key % 16384, container, })
  }
  if pos != len {
    return Err("trailing portable bytes")
  }
  Ok(bitmap)
}
