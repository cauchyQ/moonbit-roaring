///|
/// Cross-check small interchange records without expanding full-domain runs.
pub fn decode(data : Bytes) -> Result[@local.UInt32Bitmap, String] {
  let primary = match @local.decode_portable_uint32(data) {
    Err(e) => return Err(e)
    Ok(value) => value
  }
  if primary.cardinality() > 1000000UL {
    return Err(
      "cross-check exceeds one million members; use the streaming container decoder",
    )
  }
  let other = match @reference.RoaringBitmap::deserialize(data) {
    Err(_) => return Err("reference decoder rejected portable bytes")
    Ok(value) => value
  }
  if primary.cardinality() != other.size().to_uint64() {
    return Err("portable cardinalities disagree")
  }
  for value in other.iter() {
    if !primary.contains(value) {
      return Err("portable members disagree")
    }
  }
  Ok(primary)
}

///|
test "independent portable decoding includes both unsigned boundaries" {
  let original = @local.UInt32Bitmap::new()
    .add(0U)
    .add(2147483648U)
    .add(4294967295U)
  let result = decode(original.serialize_portable_compact()).unwrap()
  assert_eq(result.cardinality(), 3UL)
  assert_true(result.contains(4294967295U))
  assert_true(decode(b"bad") is Err(_))
}
