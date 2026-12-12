///|
/// Concurrency tests: one `Client`, several tasks.
///
/// A reply belongs to the request written immediately before it, so a client
/// that lets two tasks write into the same connection hands each reply to
/// whichever task reads first. These two cases pin the observable symptom:
/// the wrong value comes back, or the reply stream desynchronizes and the run
/// aborts instead of reporting a mismatch.

///|
fn concurrency_test_key(name : String) -> String {
  "test:concurrency:\{name}"
}

///|
/// Read a key as text. A failure is returned as text rather than raised, so a
/// desynchronized reply shows up in the assertion message.
async fn concurrency_read(client : @redis.Client, key : String) -> String {
  match client.get(key) {
    Ok(value) => value
    Err(error) => "<error: \{error}>"
  }
}

///|
/// Both tasks read disjoint keys 50 times each; every reply must be the value
/// of the key that task asked for, byte for byte (the payloads are non-ASCII on
/// purpose: the frame length is a byte count).
async test "two tasks, one client: 2 x 50 GETs all equal" {
  let client = @redis.Client("localhost", port=6379)
  defer client.close()
  let key_a = concurrency_test_key("get_a")
  let key_b = concurrency_test_key("get_b")
  let value_a = "张三丰-研发部-高级工程师-🚀"
  let value_b = "李四-并发任务-b-42"
  let keys = [key_a, key_b]
  let _ = client.del(keys)
  assert_true(client.set(key_a, value_a) is Ok("OK"))
  assert_true(client.set(key_b, value_b) is Ok("OK"))

  let matched : Array[Int32] = [0, 0]
  let mismatched : Array[String] = []
  @async.with_task_group(group => {
    for task in 0..<2 {
      let key = keys[task]
      let expected = if task == 0 { value_a } else { value_b }
      group.spawn_bg(async fn() {
        for round in 0..<50 {
          let got = concurrency_read(client, key)
          if got == expected {
            matched[task] += 1
          } else if mismatched.length() < 4 {
            mismatched.push(
              "task \{task} round \{round}: \{key} -> \{got}, want \{expected}",
            )
          }
        }
      })
    }
  })
  let _ = client.del(keys)
  if mismatched.length() > 0 {
    fail("GET replies crossed between tasks: \{mismatched.join(" | ")}")
  }
  assert_eq(matched, [50, 50])
}

///|
/// Each task writes and reads back its own key 50 times. A crossed reply is
/// immediately visible: `SET` must answer `OK` (never a bulk string) and `GET`
/// must return exactly the value that task just wrote.
async test "two tasks, one client: interleaved SET/GET does not cross replies" {
  let client = @redis.Client("localhost", port=6379)
  defer client.close()
  let keys = [concurrency_test_key("mix_a"), concurrency_test_key("mix_b")]
  let _ = client.del(keys)

  let matched : Array[Int32] = [0, 0]
  let mismatched : Array[String] = []
  @async.with_task_group(group => {
    for task in 0..<2 {
      let key = keys[task]
      group.spawn_bg(async fn() {
        for round in 0..<50 {
          let value = "v\{task}-\{round}-并发写入"
          match client.set(key, value) {
            Ok(reply) =>
              if reply != "OK" && mismatched.length() < 8 {
                mismatched.push("task \{task} round \{round}: SET -> \{reply}")
              }
            Err(error) =>
              if mismatched.length() < 8 {
                mismatched.push(
                  "task \{task} round \{round}: SET -> Err(\{error})",
                )
              }
          }
          let got = concurrency_read(client, key)
          if got == value {
            matched[task] += 1
          } else if mismatched.length() < 8 {
            mismatched.push(
              "task \{task} round \{round}: GET -> \{got}, want \{value}",
            )
          }
        }
      })
    }
  })
  let _ = client.del(keys)
  if mismatched.length() > 0 {
    fail("SET/GET replies crossed between tasks: \{mismatched.join(" | ")}")
  }
  assert_eq(matched, [50, 50])
}
