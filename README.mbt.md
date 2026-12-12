# oboard/redis
moonbit-redis is a modern, high performance Redis client for MoonBit.

## In-memory testing
Use `@miniredis.MiniRedis` to test Redis commands without a listening socket:

```moonbit nocheck
///|
test "direct client test" {
  let redis = @miniredis.MiniRedis()
  let client = @redis.Client(redis)
  defer client.close()

  assert_true(client.set("name", "moonbit") is Ok("OK"))
  assert_true(client.get("name") is Ok("moonbit"))
}
```

Start a real TCP server only when a test needs the network protocol:

```moonbit nocheck
///|
async test "tcp server" {
  let server = @miniredis.MiniServer::start(port=16379)
  defer server.close()
  let client = @redis.Client("127.0.0.1", port=server.port())
  defer client.close()
  assert_true(client.ping() is Ok("PONG"))
}
```

## Usage
### Basic Example
```moonbit nocheck
///|
async test "string_set_get" {
  let client = @redis.Client("localhost", port=6379)
  defer client.close()

  // SET
  let set_result = client.set("test:string", "hello_world")
  assert_true(set_result is Ok("OK"))

  // GET
  let get_result = client.get("test:string")
  assert_true(get_result is Ok("hello_world"))

  // Cleanup
  let _ = client.del(["test:string"])
}
```

### Ping
```moonbit nocheck
///|
async test "ping" {
  let client = @redis.Client("localhost", port=6379)
  defer client.close()
  let pong = client.ping()
  assert_true(pong is Ok("PONG"))
}
```

### Authentication and Database Selection
`connect` accepts optional `password?`, `username?` (Redis 6+ ACL) and `db?`
arguments. AUTH and SELECT are sent automatically after the connection is
established; failures raise `ConnectError` and close the connection.
```moonbit nocheck
///|
async test "connect_with_auth" {
  let client = @redis.Client(
    "localhost",
    port=6379,
    username="default",
    password="secret",
    db=1,
  )
  defer client.close()
  let pong = client.ping()
  assert_true(pong is Ok("PONG"))
}
```

## Concurrency
A single `Client` may be shared by several tasks. `send` holds an internal mutex
across the whole request/response exchange, so a reply always reaches the task
that wrote its request.

```moonbit nocheck
///|
async test "one client, four tasks" {
  let client = @redis.Client("localhost", port=6379)
  defer client.close()
  let seen : Array[String] = []
  @async.with_task_group(group => {
    for i in 0..<4 {
      let key = "shared:\{i}"
      let value = "value-\{i}"
      group.spawn_bg(async fn() {
        let _ = client.set(key, value)
        let read = match client.get(key) {
          Ok(read) => read
          Err(error) => error
        }
        seen.push(read)
      })
    }
  })
  // every task read back exactly what it wrote
  assert_true(seen.length() == 4)
}
```

Exchanges are serialized rather than pipelined, so one client gives the
throughput of one connection: use several clients when you need parallelism.

The raw escape hatches — `write`, `read`, `read_response`, `read_redis_value` —
do not take that mutex. They are for a caller that owns the connection and
drives framing itself, and must not run concurrently with another task's `send`.
The same holds for any multi-command sequence built from several `send` calls
(`multi`/`exec`, `watch`, a `subscribe` reply loop): each `send` is atomic, the
sequence is not.
