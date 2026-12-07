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

///|
async test "client exercises new hash, transaction, hll, lcs, scripting, acl, cluster commands on MiniRedis" {
  let server = @miniredis.MiniRedis()
  let client = @redis.Client(server)
  defer client.close()

  // Hash commands
  assert_true(client.hmset("h1", { "a": "10", "b": "hello" }) is Ok("OK"))
  assert_true(client.hsetnx("h1", "a", "99") is Ok(0))
  assert_true(client.hsetnx("h1", "c", "world") is Ok(1))
  assert_true(client.hstrlen("h1", "b") is Ok(5))
  assert_true(client.hincrby("h1", "a", 5) is Ok(15))
  assert_true(client.hincrbyfloat("h1", "a", "0.5") is Ok("15.5"))
  assert_true(
    client.hmget("h1", ["a", "c", "missing"]) is Ok(["15.5", "world", "null"]),
  )
  assert_true(client.hgetdel("h1", ["c"]) is Ok(["world"]))
  assert_true(client.hexists("h1", "c") is Ok(false))
  assert_true(client.hexpire("h1", 60, ["a"]) is Ok(["1"]))
  assert_true(client.hpersist("h1", ["a"]) is Ok(["1"]))
  assert_true(client.hscan("h1", 0) is Ok(_))
  assert_true(client.hrandfield("h1") is BulkString(Some(_)))

  // String LCS + GETEX + SET GET/IFEQ
  assert_true(client.set("s1", "ohmytext") is Ok("OK"))
  assert_true(client.set("s2", "mynewtext") is Ok("OK"))
  inspect(client.lcs("s1", "s2"), content="BulkString(Some(\"mytext\"))")
  inspect(client.lcs("s1", "s2", len=true), content="Integer(6)")
  assert_true(client.set("s1", "updated", get=true) is Ok("ohmytext"))
  assert_true(client.set("s1", "nope", condition=IFEQ("wrong")) is Err(_))
  assert_true(client.set("s1", "yes", condition=IFEQ("updated")) is Ok("OK"))
  assert_true(client.getex("s1", "30") is Ok("yes"))

  // Transactions
  assert_true(client.watch(["txkey"]) is Ok("OK"))
  assert_true(client.multi() is Ok("OK"))
  ignore(client.set("txkey", "v1"))
  assert_true(client.exec() is Array([SimpleString("OK")]))
  assert_true(client.get("txkey") is Ok("v1"))
  assert_true(client.unwatch() is Ok("OK"))

  // HyperLogLog
  assert_true(client.pfadd("hll1", ["a", "b", "c"]) is Ok(1))
  assert_true(client.pfadd("hll2", ["c", "d"]) is Ok(1))
  assert_true(client.pfcount(["hll1"]) is Ok(3))
  assert_true(client.pfcount(["hll1", "hll2"]) is Ok(4))
  assert_true(client.pfmerge("hll3", ["hll1", "hll2"]) is Ok("OK"))
  assert_true(client.pfcount(["hll3"]) is Ok(4))

  // Scripting
  let sha = match client.script_load("return 1") {
    Ok(s) => s
    Err(_) => ""
  }
  assert_true(sha != "")
  assert_true(client.script_exists([sha, "missing"]) is Ok(["1", "0"]))
  assert_true(client.script_flush() is Ok("OK"))
  assert_true(client.script_exists([sha]) is Ok(["0"]))

  // ACL, Connection, Cluster
  assert_true(client.acl_whoami() is Ok("default"))
  assert_true(client.acl_setuser("alice", ["on", "+get"]) is Ok("OK"))
  assert_true(client.acl_users() is Ok(_))
  assert_true(client.acl_deluser(["alice"]) is Ok(1))
  assert_true(client.client_setname("worker-1") is Ok("OK"))
  assert_true(client.client_getname() is Ok(Some("worker-1")))
  assert_true(client.client_setinfo("LIB-NAME", "moonbit-redis") is Ok("OK"))
  assert_true(client.cluster_keyslot("foo") is Ok(12182))
  assert_true(client.asking() is Ok("OK"))
  assert_true(client.readonly_() is Ok("OK"))
  assert_true(client.readwrite() is Ok("OK"))
}

///|
async test "miniredis supports bitmap, geo, json, list, set, zset, swapdb" {
  let server = @miniredis.MiniRedis()
  let client = @redis.Client(server)
  defer client.close()

  // Bitmap
  assert_true(client.setbit("bm", 7, One) is Ok(0))
  assert_true(client.getbit("bm", 7) is Ok(1))
  assert_true(client.bitcount("bm") is Ok(1))
  assert_true(client.bitpos("bm", One) is Ok(7))
  assert_true(client.setbit("bm2", 6, One) is Ok(0))
  assert_true(client.bitop("OR", "bm3", ["bm", "bm2"]) is Ok(1))
  assert_true(client.bitcount("bm3") is Ok(2))

  // Geo
  assert_true(
    client.geoadd("places", "13.361389", "38.115556", "Palermo") is Ok(1),
  )
  assert_true(
    client.geoadd("places", "15.087269", "37.502669", "Catania") is Ok(1),
  )
  assert_true(
    client.geodist_unit("places", "Palermo", "Catania", Kilometers)
    is Ok(Some(_)),
  )
  assert_true(client.geohash("places", ["Palermo"]) is Ok(_))
  assert_true(
    client.geosearch("places", "Palermo", "200", Kilometers)
    is Ok(["Palermo", "Catania"]),
  )

  // JSON
  assert_true(
    client.json_set(
      "doc", "$", "{\"name\":\"Ada\",\"age\":30,\"tags\":[\"a\",\"b\"]}",
    )
    is Ok(_),
  )
  assert_true(client.json_type("doc", "$.name") is Ok("string"))
  assert_true(client.json_arrlen("doc", "$.tags") is Ok(2))
  assert_true(client.json_arrappend("doc", "$.tags", ["\"c\""]) is Ok(3))
  assert_true(client.json_arrindex("doc", "$.tags", "\"b\"") is Ok(1))
  assert_true(client.json_numincrby("doc", "$.age", "5") is Ok("35"))
  assert_true(client.json_merge("doc", "$", "{\"active\":true}") is Ok("OK"))
  assert_true(client.json_toggle("doc", "$.active") is Ok(0))
  assert_true(client.json_mset([("doc2", "$", "{\"v\":1}")]) is Ok("OK"))
  assert_true(client.json_mget(["doc", "doc2"], "$.v") is Ok(["null", "1"]))

  // List bugfixes (LINSERT, LREM, LMOVE, LPOS)
  assert_true(client.rpush("lst", ["a", "b", "b", "c"]) is Ok(4))
  assert_true(
    client.linsert("lst", where_="BEFORE", pivot="c", element="x") is Ok(5),
  )
  assert_true(client.lrem("lst", count=0, value="b") is Ok(2))
  assert_true(client.lrange("lst", start=0, stop=-1) is Ok(["a", "x", "c"]))
  inspect(client.lpos("lst", element="x"), content="Integer(1)")

  // Set SINTER / SUNION / SINTERCARD / SSCAN
  assert_true(client.sadd("sa", ["1", "2", "3"]) is Ok(3))
  assert_true(client.sadd("sb", ["2", "3", "4"]) is Ok(3))
  assert_true(client.sintercard("2", ["sa", "sb"]) is Ok(2))
  assert_true(client.sinter(["sa", "sb"]) is Ok(_))
  assert_true(client.sunion(["sa", "sb"]) is Ok(_))
  assert_true(client.sscan("sa", 0, match_pattern="2") is Ok(_))

  // Sorted Set extras
  assert_true(
    client.zadd("z1", [{ score: "1", value: "a", }, { score: "2", value: "b", }])
    is Ok(2),
  )
  assert_true(
    client.zadd("z2", [{ score: "2", value: "b", }, { score: "3", value: "c", }])
    is Ok(2),
  )
  assert_true(client.zrangebyscore("z1", min="1", max="2") is Ok(["a", "b"]))
  assert_true(client.zintercard("2", ["z1", "z2"]) is Ok(1))
  assert_true(client.zdiff("2", ["z1", "z2"]) is Ok(["a"]))
  assert_true(client.zunion("2", ["z1", "z2"]) is Ok(["a", "c", "b"]))

  // SWAPDB
  assert_true(client.set("in_db0", "yes") is Ok("OK"))
  assert_true(client.swapdb("0", "1") is Ok("OK"))
  assert_true(client.exists(["in_db0"]) is Ok(0))
  assert_true(client.select("1") is Ok("OK"))
  assert_true(client.get("in_db0") is Ok("yes"))
}

///|
async test "miniserver handles TCP connections with ephemeral port and auth" {
  let server = @miniredis.MiniServer::start(
    port=0,
    username="admin",
    password="secret",
  )
  assert_true(server.port() > 0)
  @async.with_task_group(group => {
    group.spawn_bg(no_wait=true, () => server.run())
    let client = server.connect()
    assert_true(client.ping() is Ok("PONG"))
    assert_true(client.set("tcp_key", "hello") is Ok("OK"))
    assert_true(client.get("tcp_key") is Ok("hello"))
    assert_true(client.quit() is Ok("OK"))
    client.close()
    server.reset()
    let client2 = server.connect()
    assert_true(client2.exists(["tcp_key"]) is Ok(0))
    client2.close()
    server.close()
  })
}
