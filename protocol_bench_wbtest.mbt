///|
test "bench RESP small ASCII frame" (it : @bench.T) {
  let args = ["SET", "key", "value"]
  let buf = FixedArray::make(frame_length(args), b'\x00')
  it.bench(fn() { encode_frame(args, buf) })
}

///|
test "bench RESP UTF-8 frame" (it : @bench.T) {
  let args = ["SET", "utf8:key", "张三丰-研发部-高级工程师-🚀"]
  let buf = FixedArray::make(frame_length(args), b'\x00')
  it.bench(fn() { encode_frame(args, buf) })
}

///|
fn bench_repeat(unit : String, count : Int32) -> String {
  let parts : Array[String] = Array(capacity=count)
  for _ in 0..<count {
    parts.push(unit)
  }
  parts.join("")
}

///|
test "bench RESP 8KB frame" (it : @bench.T) {
  let payload = bench_repeat("abcdefghijklmnopqrstuvwxyz0123456789AB", 200)
  let args = ["SET", "large:key", payload]
  let buf = FixedArray::make(frame_length(args), b'\x00')
  it.bench(fn() { encode_frame(args, buf) })
}

///|
test "bench RESP integer parse" (it : @bench.T) {
  let data = @encoding/utf8.encode("+123456789\r\n")
  it.bench(fn() { it.keep(parse_int_bytes(data, 1, 10)) })
}
