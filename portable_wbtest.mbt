///|
/// All 65,536 keys, each represented by one inclusive run of length 65,536.
test "portable full UInt32 universe remains compressed" {
  let buf = @buffer.Buffer::Buffer()
  buf.write_uint_le(0xffff303bU)
  for _ in 0..<8192 {
    buf.write_byte(255)
  }
  for key in 0..<65536 {
    buf.write_uint16_le(key.to_uint16())
    buf.write_uint16_le(65535)
  }
  for i in 0..<65536 {
    buf.write_int_le(4 + 8192 + 8 * 65536 + 6 * i)
  }
  for _ in 0..<65536 {
    buf.write_uint16_le(1)
    buf.write_uint16_le(0)
    buf.write_uint16_le(65535)
  }
  let data = buf.to_bytes()
  let bitmap = decode_portable_uint32(data).unwrap()
  assert_eq(bitmap.cardinality(), 4294967296UL)
  assert_true(bitmap.contains(4294967295U))
  assert_true(bitmap.serialize_portable_compact() == data)
  assert_true(decode_portable(data) is Err(_))
}
