///|
test "miniredis executes common commands in memory" {
  let redis = @miniredis.MiniRedis()
  inspect(redis.send(["PING"]), content="SimpleString(\"PONG\")")
  inspect(
    redis.send(["SET", "name", "moonbit"]),
    content="SimpleString(\"OK\")",
  )
  inspect(redis.send(["GET", "name"]), content="BulkString(Some(\"moonbit\"))")
  inspect(redis.send(["INCR", "counter"]), content="Integer(1)")
  inspect(redis.send(["INCRBY", "counter", "4"]), content="Integer(5)")
  inspect(redis.send(["LPUSH", "queue", "a", "b"]), content="Integer(2)")
  inspect(
    redis.send(["LRANGE", "queue", "0", "-1"]),
    content="Array([BulkString(Some(\"b\")), BulkString(Some(\"a\"))])",
  )
  inspect(redis.send(["HSET", "user", "name", "Ada"]), content="Integer(1)")
  inspect(
    redis.send(["HGET", "user", "name"]),
    content="BulkString(Some(\"Ada\"))",
  )
  redis.reset()
  inspect(redis.send(["DBSIZE"]), content="Integer(0)")
}

///|
async test "redis client connects directly to MiniRedis" {
  let server = @miniredis.MiniRedis()
  let client = @redis.Client(server)
  defer client.close()
  assert_true(client.set("direct", "yes") is Ok("OK"))
  assert_true(client.get("direct") is Ok("yes"))
  assert_true(client.incr("count") is Ok(1))
}

///|
test "miniredis supports broader core command families" {
  let server = @miniredis.MiniRedis()
  inspect(
    server.send(["SET", "ttl", "v", "PX", "30000"]),
    content="SimpleString(\"OK\")",
  )
  inspect(server.send(["PTTL", "ttl"]), content="Integer(30000)")
  inspect(
    server.send(["SET", "only-new", "a", "NX"]),
    content="SimpleString(\"OK\")",
  )
  inspect(
    server.send(["SET", "only-new", "b", "NX"]),
    content="BulkString(None)",
  )
  inspect(server.send(["HSET", "h", "a", "1", "b", "2"]), content="Integer(2)")
  inspect(
    server.send(["HMGET", "h", "a", "missing"]),
    content="Array([BulkString(Some(\"1\")), BulkString(None)])",
  )
  inspect(server.send(["LPUSH", "l", "a", "b"]), content="Integer(2)")
  inspect(server.send(["LTRIM", "l", "0", "0"]), content="SimpleString(\"OK\")")
  inspect(
    server.send(["LRANGE", "l", "0", "-1"]),
    content="Array([BulkString(Some(\"b\"))])",
  )
  inspect(server.send(["SADD", "s1", "a", "b"]), content="Integer(2)")
  inspect(server.send(["SADD", "s2", "b", "c"]), content="Integer(2)")
  inspect(
    server.send(["SINTER", "s1", "s2"]),
    content="Array([BulkString(Some(\"b\"))])",
  )
  inspect(server.send(["ZADD", "z", "1", "a", "2", "b"]), content="Integer(2)")
  inspect(server.send(["ZREVRANK", "z", "a"]), content="Integer(1)")
  inspect(
    server.send(["ZPOPMAX", "z"]),
    content="Array([BulkString(Some(\"b\")), BulkString(Some(\"2\"))])",
  )
  inspect(
    server.send(["XADD", "events", "1-0", "name", "Ada"]),
    content="BulkString(Some(\"1-0\"))",
  )
  inspect(server.send(["XLEN", "events"]), content="Integer(1)")
  assert_true(server.send(["XRANGE", "events", "-", "+"]) is Array(_))
  inspect(server.send(["MULTI"]), content="SimpleString(\"OK\")")
  inspect(server.send(["SET", "tx", "ok"]), content="SimpleString(\"QUEUED\")")
  inspect(server.send(["EXEC"]), content="Array([SimpleString(\"OK\")])")
  inspect(server.send(["GET", "tx"]), content="BulkString(Some(\"ok\"))")
}
