///|
test "bench parse simple string" (it : @bench.T) {
  it.bench(fn() { it.keep(@redis.parse_redis_response("+OK\r\n")) })
}

///|
test "bench parse bulk string" (it : @bench.T) {
  it.bench(fn() { it.keep(@redis.parse_redis_response("$5\r\nhello\r\n")) })
}

///|
test "bench parse UTF-8 bulk string" (it : @bench.T) {
  it.bench(fn() {
    it.keep(@redis.parse_redis_response("$19\r\n张三丰-研发部\r\n"))
  })
}
