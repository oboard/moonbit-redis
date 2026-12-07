///|
pub struct MiniContext {
  priv mut db : Int32
  priv mut authenticated : Bool
  priv mut in_multi : Bool
  priv queued : Array[Array[String]]
  priv subscriptions : @hashset.HashSet[String]
  priv mut client_name : String?
  priv watched : @hashset.HashSet[String]
}

///|
pub fn MiniContext::MiniContext() -> MiniContext {
  {
    db: 0,
    authenticated: true,
    in_multi: false,
    queued: [],
    subscriptions: @hashset.HashSet([]),
    client_name: None,
    watched: @hashset.HashSet([]),
  }
}

///|
fn parse_int(text : String) -> Int32? {
  Some(@string.parse_int(text)) catch {
    _ => None
  }
}

///|
fn parse_int64(text : String) -> Int64? {
  Some(@string.parse_int64(text)) catch {
    _ => None
  }
}

///|
fn parse_double(text : String) -> Double? {
  Some(@string.parse_double(text)) catch {
    _ => None
  }
}

///|
pub fn MiniStore::execute(
  self : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() == 0 {
    return err("ERR empty command")
  }
  let command = args[0].to_upper()
  if ctx.in_multi &&
    command != "EXEC" &&
    command != "DISCARD" &&
    command != "MULTI" {
    ctx.queued.push(args.copy())
    return simple("QUEUED")
  }
  if ctx.in_multi && command == "EXEC" {
    let responses : Array[@redis.RedisValue] = []
    let commands = ctx.queued.copy()
    ctx.queued.clear()
    ctx.in_multi = false
    for queued in commands {
      responses.push(self.execute(ctx, queued))
    }
    return array(responses)
  }
  match command {
    "PING" => simple(if args.length() > 1 { args[1] } else { "PONG" })
    "ECHO" =>
      if args.length() == 2 {
        bulk(Some(args[1]))
      } else {
        err("ERR wrong number of arguments")
      }
    "SELECT" => execute_select(self, ctx, args)
    "DBSIZE" => integer(self.keys(ctx.db).length())
    "FLUSHDB" => {
      self.flushdb(ctx.db)
      simple("OK")
    }
    "FLUSHALL" => {
      self.flushall()
      simple("OK")
    }
    "KEYS" => execute_keys(self, ctx, args)
    "SCAN" => execute_scan(self, ctx, args)
    "RANDOMKEY" => bulk(self.keys(ctx.db).get(0))
    "RENAME" | "RENAMENX" => execute_rename(self, ctx, args)
    "TOUCH" => integer(self.exists(ctx.db, args[1:].to_owned()))
    "UNLINK" => integer(self.del(ctx.db, args[1:].to_owned()))
    "COPY" => execute_copy(self, ctx, args)
    "MOVE" => execute_move(self, ctx, args)
    "SWAPDB" => execute_swapdb(self, args)
    "SORT" | "SORT_RO" => execute_sort(self, ctx, args)
    "EXISTS" =>
      if args.length() < 2 {
        err("ERR wrong number of arguments")
      } else {
        integer(self.exists(ctx.db, args[1:].to_owned()))
      }
    "DEL" =>
      if args.length() < 2 {
        err("ERR wrong number of arguments")
      } else {
        integer(self.del(ctx.db, args[1:].to_owned()))
      }
    "TYPE" => execute_type(self, ctx, args)
    "SET" =>
      if args.length() < 3 {
        err("ERR wrong number of arguments")
      } else {
        execute_set_string(self, ctx, args)
      }
    "GET" =>
      if args.length() != 2 {
        err("ERR wrong number of arguments")
      } else {
        bulk(self.get(ctx.db, args[1]))
      }
    "APPEND" => execute_append(self, ctx, args)
    "GETDEL" => execute_getdel(self, ctx, args)
    "GETEX" => execute_getex(self, ctx, args)
    "GETSET" => execute_getset(self, ctx, args)
    "GETRANGE" | "SUBSTR" => execute_getrange(self, ctx, args)
    "SETRANGE" => execute_setrange(self, ctx, args)
    "SETNX" => execute_setnx(self, ctx, args)
    "SETEX" | "PSETEX" => execute_setex(self, ctx, args)
    "MSETNX" => execute_msetnx(self, ctx, args)
    "INCRBYFLOAT" => execute_incrbyfloat(self, ctx, args)
    "LCS" => execute_lcs(self, ctx, args)
    "SETBIT"
    | "GETBIT"
    | "BITCOUNT"
    | "BITPOS"
    | "BITOP"
    | "BITFIELD"
    | "BITFIELD_RO" => execute_bitmap(self, ctx, args)
    "PFADD" | "PFCOUNT" | "PFMERGE" | "PFDEBUG" | "PFSELFTEST" =>
      execute_hll(self, ctx, args)
    "GEOADD"
    | "GEOPOS"
    | "GEODIST"
    | "GEOHASH"
    | "GEORADIUS"
    | "GEORADIUS_RO"
    | "GEORADIUSBYMEMBER"
    | "GEORADIUSBYMEMBER_RO"
    | "GEOSEARCH"
    | "GEOSEARCHSTORE" => execute_geo(self, ctx, args)
    "JSON.SET"
    | "JSON.GET"
    | "JSON.DEL"
    | "JSON.FORGET"
    | "JSON.TYPE"
    | "JSON.STRLEN"
    | "JSON.STRAPPEND"
    | "JSON.ARRLEN"
    | "JSON.ARRAPPEND"
    | "JSON.ARRINSERT"
    | "JSON.ARRPOP"
    | "JSON.ARRTRIM"
    | "JSON.ARRINDEX"
    | "JSON.OBJKEYS"
    | "JSON.OBJLEN"
    | "JSON.NUMINCRBY"
    | "JSON.NUMMULTBY"
    | "JSON.TOGGLE"
    | "JSON.CLEAR"
    | "JSON.MERGE"
    | "JSON.MGET"
    | "JSON.MSET"
    | "JSON.RESP"
    | "JSON.DEBUG" => execute_json(self, ctx, args)
    "STRLEN" =>
      if args.length() != 2 {
        err("ERR wrong number of arguments")
      } else {
        integer(
          @encoding/utf8.encode(self.get(ctx.db, args[1]).unwrap_or("")).length(),
        )
      }
    "INCR" | "DECR" | "INCRBY" | "DECRBY" => execute_integer(self, ctx, args)
    "MGET" => execute_mget(self, ctx, args)
    "MSET" => execute_mset(self, ctx, args)
    "LPUSH"
    | "RPUSH"
    | "LPOP"
    | "RPOP"
    | "LLEN"
    | "LRANGE"
    | "LINDEX"
    | "LREM"
    | "LSET"
    | "LTRIM"
    | "LPUSHX"
    | "RPUSHX"
    | "LINSERT"
    | "RPOPLPUSH"
    | "LMOVE" => execute_list(self, ctx, args)
    "LPOS" | "LMPOP" | "BLPOP" | "BRPOP" | "BRPOPLPUSH" | "BLMOVE" | "BLMPOP" =>
      execute_list_extra(self, ctx, args)
    "HSET"
    | "HGET"
    | "HDEL"
    | "HKEYS"
    | "HVALS"
    | "HGETALL"
    | "HEXISTS"
    | "HLEN"
    | "HMSET"
    | "HMGET"
    | "HSETNX"
    | "HSTRLEN"
    | "HINCRBY"
    | "HINCRBYFLOAT" => execute_hash(self, ctx, args)
    "HRANDFIELD"
    | "HSCAN"
    | "HGETDEL"
    | "HGETEX"
    | "HSETEX"
    | "HEXPIRE"
    | "HEXPIREAT"
    | "HEXPIRETIME"
    | "HPEXPIRE"
    | "HPEXPIREAT"
    | "HPEXPIRETIME"
    | "HTTL"
    | "HPTTL"
    | "HPERSIST" => execute_hash_extra(self, ctx, args)
    "SADD"
    | "SREM"
    | "SCARD"
    | "SISMEMBER"
    | "SMEMBERS"
    | "SPOP"
    | "SRANDMEMBER"
    | "SMISMEMBER"
    | "SMOVE"
    | "SUNION"
    | "SINTER"
    | "SDIFF"
    | "SUNIONSTORE"
    | "SINTERSTORE"
    | "SDIFFSTORE" => execute_set(self, ctx, args)
    "SINTERCARD" | "SSCAN" => execute_set_extra(self, ctx, args)
    "ZADD"
    | "ZREM"
    | "ZCARD"
    | "ZSCORE"
    | "ZRANK"
    | "ZRANGE"
    | "ZREVRANGE"
    | "ZINCRBY"
    | "ZREVRANK"
    | "ZMSCORE"
    | "ZCOUNT"
    | "ZREMRANGEBYRANK"
    | "ZREMRANGEBYSCORE"
    | "ZPOPMIN"
    | "ZPOPMAX"
    | "ZRANDMEMBER" => execute_zset(self, ctx, args)
    "ZRANGEBYSCORE"
    | "ZREVRANGEBYSCORE"
    | "ZRANGEBYLEX"
    | "ZREVRANGEBYLEX"
    | "ZLEXCOUNT"
    | "ZREMRANGEBYLEX"
    | "ZRANGESTORE"
    | "ZDIFF"
    | "ZDIFFSTORE"
    | "ZINTER"
    | "ZINTERSTORE"
    | "ZINTERCARD"
    | "ZUNION"
    | "ZUNIONSTORE"
    | "ZMPOP"
    | "BZPOPMIN"
    | "BZPOPMAX"
    | "BZMPOP"
    | "ZSCAN" => execute_zset_extra(self, ctx, args)
    "EXPIRE"
    | "PEXPIRE"
    | "EXPIREAT"
    | "PEXPIREAT"
    | "EXPIRETIME"
    | "PEXPIRETIME"
    | "TTL"
    | "PTTL"
    | "PERSIST" => execute_ttl(self, ctx, args)
    "XADD"
    | "XLEN"
    | "XRANGE"
    | "XREVRANGE"
    | "XDEL"
    | "XTRIM"
    | "XREAD"
    | "XGROUP"
    | "XACK"
    | "XPENDING"
    | "XINFO"
    | "XCLAIM"
    | "XAUTOCLAIM" => execute_stream(self, ctx, args)
    "XREADGROUP" | "XSETID" | "XACKDEL" | "XDELEX" =>
      execute_stream_extra(self, ctx, args)
    "PUBLISH" | "SPUBLISH" => integer(0)
    "SUBSCRIBE" | "PSUBSCRIBE" | "SSUBSCRIBE" => execute_subscribe(ctx, args)
    "UNSUBSCRIBE" | "PUNSUBSCRIBE" | "SUNSUBSCRIBE" =>
      execute_unsubscribe(ctx, args)
    "PUBSUB" => execute_pubsub(ctx, args)
    "MULTI" => {
      ctx.in_multi = true
      ctx.queued.clear()
      simple("OK")
    }
    "DISCARD" => {
      ctx.in_multi = false
      ctx.queued.clear()
      ctx.watched.clear()
      simple("OK")
    }
    "WATCH" => {
      for k in args[1:] {
        ctx.watched.insert(k)
      }
      simple("OK")
    }
    "UNWATCH" => {
      ctx.watched.clear()
      simple("OK")
    }
    "EXEC" => err("ERR EXEC without MULTI")
    "OBJECT" => execute_object(self, ctx, args)
    "DUMP" =>
      if args.length() == 2 {
        bulk(self.get(ctx.db, args[1]))
      } else {
        err("ERR wrong number of arguments")
      }
    "RESTORE" =>
      if args.length() >= 4 {
        self.set(ctx.db, args[1], args[3])
        simple("OK")
      } else {
        err("ERR wrong number of arguments")
      }
    "MIGRATE" => simple("OK")
    "HELLO" =>
      array([
        bulk(Some("server")),
        bulk(Some("miniredis")),
        bulk(Some("proto")),
        integer(2),
      ])
    "INFO" =>
      bulk(
        Some(
          "# Server\r\nredis_version:7.2.0\r\n# Clients\r\nconnected_clients:1\r\n",
        ),
      )
    "TIME" => {
      let now_ms = @async.now()
      let secs = now_ms / 1000
      let usecs = now_ms % 1000 * 1000
      array([bulk(Some(secs.to_string())), bulk(Some(usecs.to_string()))])
    }
    "LASTSAVE" => integer((@async.now() / 1000).to_int())
    "ROLE" => array([bulk(Some("master")), integer(0), array([])])
    "COMMAND" => execute_command_cmd(args)
    "CONFIG" => execute_config(self, args)
    "ACL" => execute_acl(self, args)
    "CLIENT" => execute_client_cmd(ctx, args)
    "SCRIPT" => execute_script(self, args)
    "EVAL" | "EVAL_RO" | "EVALSHA" | "EVALSHA_RO" | "FCALL" | "FCALL_RO" =>
      bulk(None)
    "FUNCTION" =>
      if args.length() >= 2 && args[1].to_upper() == "LIST" {
        array([])
      } else if args.length() >= 2 && args[1].to_upper() == "DUMP" {
        bulk(Some(""))
      } else {
        simple("OK")
      }
    "CLUSTER" => execute_cluster(self, ctx, args)
    "ASKING" | "READONLY" | "READWRITE" => simple("OK")
    "AUTH" => simple("OK")
    "RESET" => {
      ctx.db = 0
      ctx.in_multi = false
      ctx.queued.clear()
      ctx.watched.clear()
      ctx.client_name = None
      simple("RESET")
    }
    "SLOWLOG" =>
      if args.length() >= 2 && args[1].to_upper() == "LEN" {
        integer(0)
      } else if args.length() >= 2 && args[1].to_upper() == "GET" {
        array([])
      } else {
        simple("OK")
      }
    "MEMORY" =>
      if args.length() >= 2 && args[1].to_upper() == "USAGE" {
        integer(64)
      } else if args.length() >= 2 && args[1].to_upper() == "STATS" {
        array([])
      } else {
        simple("OK")
      }
    "WAIT" | "WAITAOF" => integer(0)
    "LOLWUT" => bulk(Some("Redis ver. 7.2.0 (miniredis)"))
    "SAVE"
    | "BGSAVE"
    | "BGREWRITEAOF"
    | "LATENCY"
    | "MODULE"
    | "DEBUG"
    | "SHUTDOWN"
    | "REPLICAOF"
    | "SLAVEOF"
    | "REPLCONF"
    | "SYNC"
    | "PSYNC"
    | "MONITOR"
    | "FAILOVER" => simple("OK")
    "QUIT" => simple("OK")
    _ => err("ERR unknown command '" + args[0] + "'")
  }
}

///|
fn execute_select(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() != 2 {
    return err("ERR wrong number of arguments")
  }
  match parse_int(args[1]) {
    None => err("ERR invalid DB index")
    Some(db) =>
      if db >= 0 && db < store.db_count() {
        ctx.db = db
        simple("OK")
      } else {
        err("DB index is out of range")
      }
  }
}

///|
fn execute_keys(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let items : Array[@redis.RedisValue] = []
  for key in store.keys(ctx.db) {
    if args.length() < 2 || glob_match(args[1], key) {
      items.push(bulk(Some(key)))
    }
  }
  array(items)
}

///|
fn glob_match(pattern : String, value : String) -> Bool {
  if pattern == "*" {
    return true
  }
  let parts = pattern.split("*")
  let mut offset = 0
  for part in parts {
    if part == "" {
      continue
    }
    match value[offset:].to_owned().find(part) {
      Some(index) => offset += index + part.length()
      None => return false
    }
  }
  true
}

///|
fn execute_scan(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let mut pattern = "*"
  let mut i = 2
  while i + 1 < args.length() {
    if args[i].to_upper() == "MATCH" {
      pattern = args[i + 1]
    }
    i += 2
  }
  let keys : Array[@redis.RedisValue] = []
  for key in store.keys(ctx.db) {
    if glob_match(pattern, key) {
      keys.push(bulk(Some(key)))
    }
  }
  array([bulk(Some("0")), array(keys)])
}

///|
fn execute_set_string(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let previous = store.get(ctx.db, args[1])
  let mut nx = false
  let mut xx = false
  let mut ifeq : String? = None
  let mut get_old = false
  let mut keep_ttl = false
  let mut expire_ms : Int64? = None
  let mut expire_at_ms : Int64? = None
  let mut i = 3
  while i < args.length() {
    let option = args[i].to_upper()
    if option == "NX" {
      nx = true
    } else if option == "XX" {
      xx = true
    } else if option == "GET" {
      get_old = true
    } else if option == "KEEPTTL" {
      keep_ttl = true
    } else if option == "IFEQ" {
      if i + 1 >= args.length() {
        return err("ERR syntax error")
      }
      ifeq = Some(args[i + 1])
      i += 1
    } else if option == "EX" || option == "PX" {
      if i + 1 >= args.length() {
        return err("ERR syntax error")
      }
      match parse_int64(args[i + 1]) {
        Some(amount) =>
          expire_ms = Some(if option == "EX" { amount * 1000 } else { amount })
        None => return err("ERR invalid expire time")
      }
      i += 1
    } else if option == "EXAT" || option == "PXAT" {
      if i + 1 >= args.length() {
        return err("ERR syntax error")
      }
      match parse_int64(args[i + 1]) {
        Some(ts) =>
          expire_at_ms = Some(if option == "EXAT" { ts * 1000 } else { ts })
        None => return err("ERR invalid expire time")
      }
      i += 1
    } else {
      return err("ERR syntax error")
    }
    i += 1
  }
  let exists = store.data(ctx.db, args[1]) is Some(_)
  if (nx && exists) || (xx && !exists) {
    return if get_old { bulk(previous) } else { bulk(None) }
  }
  if ifeq is Some(expected) {
    match previous {
      Some(actual) if actual == expected => ()
      _ => return if get_old { bulk(previous) } else { bulk(None) }
    }
  }
  if keep_ttl {
    store.set_keep_ttl(ctx.db, args[1], args[2])
  } else {
    store.set(ctx.db, args[1], args[2])
  }
  if expire_ms is Some(ms) {
    ignore(store.expire(ctx.db, args[1], ms))
  } else if expire_at_ms is Some(deadline) {
    ignore(store.expire_at(ctx.db, args[1], deadline))
  }
  if get_old {
    bulk(previous)
  } else {
    simple("OK")
  }
}

///|
fn execute_getdel(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() != 2 {
    return err("ERR wrong number of arguments")
  }
  let previous = store.get(ctx.db, args[1])
  ignore(store.del(ctx.db, [args[1]]))
  bulk(previous)
}

///|
fn execute_getset(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() != 3 {
    return err("ERR wrong number of arguments")
  }
  let previous = store.get(ctx.db, args[1])
  store.set(ctx.db, args[1], args[2])
  bulk(previous)
}

///|
fn execute_getrange(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() != 4 {
    return err("ERR wrong number of arguments")
  }
  let text = store.get(ctx.db, args[1]).unwrap_or("")
  let bytes = @encoding/utf8.encode(text)
  let mut start = parse_int(args[2]).unwrap_or(0)
  let mut end = parse_int(args[3]).unwrap_or(0)
  if start < 0 {
    start += bytes.length()
  }
  if end < 0 {
    end += bytes.length()
  }
  start = start.max(0).min(bytes.length())
  end = end.min(bytes.length() - 1)
  if start > end {
    return bulk(Some(""))
  }
  bulk(Some(@encoding/utf8.decode(bytes[start:end + 1]) catch { _ => "" }))
}

///|
fn execute_setrange(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() != 4 {
    return err("ERR wrong number of arguments")
  }
  let offset = parse_int(args[2]).unwrap_or(-1)
  if offset < 0 || offset > 1_000_000 {
    return err("ERR invalid offset")
  }
  let old = store.get(ctx.db, args[1]).unwrap_or("")
  let prefix = if offset < old.length() {
    old[:offset].to_owned()
  } else {
    old + "\u0000".repeat(offset - old.length())
  }
  let suffix_start = (offset + args[3].length()).min(old.length())
  let value = prefix + args[3] + old[suffix_start:].to_owned()
  store.set(ctx.db, args[1], value)
  integer(value.length())
}

///|
fn execute_setnx(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() != 3 {
    return err("ERR wrong number of arguments")
  }
  if store.data(ctx.db, args[1]) is Some(_) {
    integer(0)
  } else {
    store.set(ctx.db, args[1], args[2])
    integer(1)
  }
}

///|
fn execute_setex(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() != 4 {
    return err("ERR wrong number of arguments")
  }
  let ttl = parse_int(args[2]).unwrap_or(0)
  store.set(ctx.db, args[1], args[3])
  ignore(
    store.expire(
      ctx.db,
      args[1],
      if args[0].to_upper() == "SETEX" {
        ttl.to_int64() * 1000
      } else {
        ttl.to_int64()
      },
    ),
  )
  simple("OK")
}

///|
fn execute_msetnx(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() < 3 || (args.length() - 1) % 2 != 0 {
    return err("ERR wrong number of arguments")
  }
  let mut i = 1
  while i < args.length() {
    if store.data(ctx.db, args[i]) is Some(_) {
      return integer(0)
    }
    i += 2
  }
  ignore(execute_mset(store, ctx, args))
  integer(1)
}

///|
fn execute_incrbyfloat(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() != 3 {
    return err("ERR wrong number of arguments")
  }
  match
    (
      parse_double(store.get(ctx.db, args[1]).unwrap_or("0")),
      parse_double(args[2]),
    ) {
    (Some(old), Some(delta)) => {
      let value = old + delta
      store.set(ctx.db, args[1], value.to_string())
      bulk(Some(value.to_string()))
    }
    _ => err("ERR value is not a valid float")
  }
}

///|
fn execute_copy(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() < 3 {
    return err("ERR wrong number of arguments")
  }
  match store.data(ctx.db, args[1]) {
    None => integer(0)
    Some(value) => {
      store.set_data(ctx.db, args[2], value)
      integer(1)
    }
  }
}

///|
fn execute_rename(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() != 3 {
    return err("ERR wrong number of arguments")
  }
  match store.data(ctx.db, args[1]) {
    None => err("ERR no such key")
    Some(value) => {
      if args[0].to_upper() == "RENAMENX" &&
        store.data(ctx.db, args[2]) is Some(_) {
        return integer(0)
      }
      store.set_data(ctx.db, args[2], value)
      ignore(store.del(ctx.db, [args[1]]))
      if args[0].to_upper() == "RENAMENX" {
        integer(1)
      } else {
        simple("OK")
      }
    }
  }
}

///|
fn execute_move(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() != 3 {
    return err("ERR wrong number of arguments")
  }
  match parse_int(args[2]) {
    Some(db) if db >= 0 && db < store.db_count() =>
      match store.data(ctx.db, args[1]) {
        Some(value) => {
          store.set_data(db, args[1], value)
          ignore(store.del(ctx.db, [args[1]]))
          integer(1)
        }
        None => integer(0)
      }
    _ => err("ERR DB index is out of range")
  }
}

///|
fn execute_swapdb(store : MiniStore, args : Array[String]) -> @redis.RedisValue {
  if args.length() != 3 {
    return err("ERR wrong number of arguments")
  }
  match (parse_int(args[1]), parse_int(args[2])) {
    (Some(db1), Some(db2)) =>
      if store.swapdb(db1, db2) {
        simple("OK")
      } else {
        err("ERR DB index is out of range")
      }
    _ => err("ERR invalid DB index")
  }
}

///|
fn execute_sort(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  match store.data(ctx.db, args[1]) {
    Some(MiniList(values)) => {
      values.sort()
      array(values.map(value => bulk(Some(value))))
    }
    Some(MiniSet(values)) => {
      let items = values.to_array()
      items.sort()
      array(items.map(value => bulk(Some(value))))
    }
    _ => array([])
  }
}

///|
fn execute_type(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() != 2 {
    return err("ERR wrong number of arguments")
  }
  match store.data(ctx.db, args[1]) {
    None => simple("none")
    Some(MiniString(_)) => simple("string")
    Some(MiniList(_)) => simple("list")
    Some(MiniHash(_)) => simple("hash")
    Some(MiniSet(_)) => simple("set")
    Some(MiniZSet(_)) => simple("zset")
    Some(MiniStream(_)) => simple("stream")
    Some(MiniHll(_)) => simple("string")
    Some(MiniGeo(_)) => simple("zset")
    Some(MiniJson(_)) => simple("ReJSON-RL")
  }
}

///|
fn execute_append(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() != 3 {
    return err("ERR wrong number of arguments")
  }
  let value = store.get(ctx.db, args[1]).unwrap_or("") + args[2]
  store.set(ctx.db, args[1], value)
  integer(@encoding/utf8.encode(value).length())
}

///|
fn execute_mget(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() < 2 {
    return err("ERR wrong number of arguments")
  }
  let items : Array[@redis.RedisValue] = []
  for key in args[1:].to_owned() {
    items.push(bulk(store.get(ctx.db, key)))
  }
  array(items)
}

///|
fn execute_mset(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() < 3 || (args.length() - 1) % 2 != 0 {
    return err("ERR wrong number of arguments")
  }
  let mut i = 1
  while i < args.length() {
    store.set(ctx.db, args[i], args[i + 1])
    i += 2
  }
  simple("OK")
}

///|
fn execute_integer(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() < 2 {
    return err("ERR wrong number of arguments")
  }
  let command = args[0].to_upper()
  let mut increment : Int32 = 1
  if command == "INCRBY" || command == "DECRBY" {
    if args.length() != 3 {
      return err("ERR wrong number of arguments")
    }
    match parse_int(args[2]) {
      Some(value) => increment = value
      None => return err("ERR value is not an integer or out of range")
    }
  }
  match parse_int(store.get(ctx.db, args[1]).unwrap_or("0")) {
    None => err("ERR value is not an integer or out of range")
    Some(old) => {
      let next = if command == "DECR" || command == "DECRBY" {
        old - increment
      } else {
        old + increment
      }
      store.set(ctx.db, args[1], next.to_string())
      integer(next)
    }
  }
}

///|
fn execute_list(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let command = args[0].to_upper()
  if args.length() < 2 {
    return err("ERR wrong number of arguments")
  }
  let values = match store.data(ctx.db, args[1]) {
    Some(MiniList(list)) => list.copy()
    _ => []
  }
  match command {
    "LPUSH" => {
      if args.length() < 3 {
        return err("ERR wrong number of arguments")
      }
      for i in 2..<args.length() {
        values.insert(0, args[i])
      }
      store.set_data(ctx.db, args[1], MiniList(values))
      integer(values.length())
    }
    "RPUSH" => {
      if args.length() < 3 {
        return err("ERR wrong number of arguments")
      }
      for i in 2..<args.length() {
        values.push(args[i])
      }
      store.set_data(ctx.db, args[1], MiniList(values))
      integer(values.length())
    }
    "LPOP" | "RPOP" => {
      if values.is_empty() {
        return bulk(None)
      }
      let value = if command == "LPOP" {
        values.remove(0)
      } else {
        values.pop().unwrap_or("")
      }
      if values.is_empty() {
        ignore(store.del(ctx.db, [args[1]]))
      } else {
        store.set_data(ctx.db, args[1], MiniList(values))
      }
      bulk(Some(value))
    }
    "LPUSHX" | "RPUSHX" => {
      if store.data(ctx.db, args[1]) is None {
        return integer(0)
      }
      for i in 2..<args.length() {
        if command == "LPUSHX" {
          values.insert(0, args[i])
        } else {
          values.push(args[i])
        }
      }
      store.set_data(ctx.db, args[1], MiniList(values))
      integer(values.length())
    }
    "LLEN" => integer(values.length())
    "LRANGE" => execute_lrange(values, args)
    "LINDEX" => execute_lindex(values, args)
    "LREM" => execute_lrem(store, ctx, values, args)
    "LSET" => {
      if args.length() != 4 {
        return err("ERR wrong number of arguments")
      }
      let index = parse_int(args[2]).unwrap_or(-1)
      let normalized = if index < 0 { values.length() + index } else { index }
      if normalized < 0 || normalized >= values.length() {
        return err("ERR index out of range")
      }
      values[normalized] = args[3]
      store.set_data(ctx.db, args[1], MiniList(values))
      simple("OK")
    }
    "LTRIM" => {
      if args.length() != 4 {
        return err("ERR wrong number of arguments")
      }
      let raw_start = parse_int(args[2]).unwrap_or(0)
      let raw_end = parse_int(args[3]).unwrap_or(-1)
      let start = if raw_start < 0 {
        values.length() + raw_start
      } else {
        raw_start
      }
      let end = if raw_end < 0 { values.length() + raw_end } else { raw_end }
      let kept : Array[String] = if start > end ||
        start >= values.length() ||
        end < 0 {
        []
      } else {
        values[start.max(0):end.min(values.length() - 1) + 1].to_owned()
      }
      if kept.is_empty() {
        ignore(store.del(ctx.db, [args[1]]))
      } else {
        store.set_data(ctx.db, args[1], MiniList(kept))
      }
      simple("OK")
    }
    "LINSERT" => {
      if args.length() != 5 {
        return err("ERR wrong number of arguments")
      }
      let before = args[2].to_upper() == "BEFORE"
      let mut index = 0
      while index < values.length() && values[index] != args[3] {
        index += 1
      }
      if index == values.length() {
        return integer(-1)
      }
      values.insert(if before { index } else { index + 1 }, args[4])
      store.set_data(ctx.db, args[1], MiniList(values))
      integer(values.length())
    }
    "RPOPLPUSH" | "LMOVE" => execute_move_list(store, ctx, args, values)
    _ => err("ERR unknown list command")
  }
}

///|
fn normalize_list_index(index : Int32, length : Int32) -> Int32 {
  if index < 0 {
    (length + index).max(0)
  } else {
    index.min(length)
  }
}

///|
fn execute_move_list(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
  source : Array[String],
) -> @redis.RedisValue {
  let command = args[0].to_upper()
  if command == "LMOVE" || command == "BLMOVE" {
    if args.length() < 5 {
      return err("ERR wrong number of arguments")
    }
  } else if args.length() < 3 {
    return err("ERR wrong number of arguments")
  }
  if source.is_empty() {
    return bulk(None)
  }
  let from_left = (command == "LMOVE" || command == "BLMOVE") &&
    args[3].to_upper() == "LEFT"
  let to_right = (command == "LMOVE" || command == "BLMOVE") &&
    args[4].to_upper() == "RIGHT"
  let value = if from_left {
    source.remove(0)
  } else {
    source.pop().unwrap_or("")
  }
  if args[1] == args[2] {
    if to_right {
      source.push(value)
    } else {
      source.insert(0, value)
    }
    store.set_data(ctx.db, args[1], MiniList(source))
    return bulk(Some(value))
  }
  if source.is_empty() {
    ignore(store.del(ctx.db, [args[1]]))
  } else {
    store.set_data(ctx.db, args[1], MiniList(source))
  }
  let destination : Array[String] = match store.data(ctx.db, args[2]) {
    Some(MiniList(items)) => items.copy()
    _ => []
  }
  if to_right {
    destination.push(value)
  } else {
    destination.insert(0, value)
  }
  store.set_data(ctx.db, args[2], MiniList(destination))
  bulk(Some(value))
}

///|
fn execute_lrange(
  values : Array[String],
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() != 4 {
    return err("ERR wrong number of arguments")
  }
  let mut start = parse_int(args[2]).unwrap_or(0)
  let mut end = parse_int(args[3]).unwrap_or(0)
  if start < 0 {
    start = values.length() + start
  }
  if end < 0 {
    end = values.length() + end
  }
  if start < 0 {
    start = 0
  }
  if end >= values.length() {
    end = values.length() - 1
  }
  let items : Array[@redis.RedisValue] = []
  let mut i = start
  while i <= end && i < values.length() {
    items.push(bulk(Some(values[i])))
    i += 1
  }
  array(items)
}

///|
fn execute_lindex(
  values : Array[String],
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() != 3 {
    return err("ERR wrong number of arguments")
  }
  let mut index = parse_int(args[2]).unwrap_or(0)
  if index < 0 {
    index = values.length() + index
  }
  if index >= 0 && index < values.length() {
    bulk(Some(values[index]))
  } else {
    bulk(None)
  }
}

///|
fn execute_lrem(
  store : MiniStore,
  ctx : MiniContext,
  mut_values : Array[String],
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() != 4 {
    return err("ERR wrong number of arguments")
  }
  let count = parse_int(args[2]).unwrap_or(0)
  let target = args[3]
  let mut removed = 0
  let mut i = if count < 0 { mut_values.length() - 1 } else { 0 }
  while (count < 0 && i >= 0) || (count >= 0 && i < mut_values.length()) {
    if mut_values[i] == target &&
      (
        count == 0 ||
        (count > 0 && count > removed) ||
        (count < 0 && count < 0 - removed)
      ) {
      ignore(mut_values.remove(i))
      removed += 1
      if count < 0 {
        i -= 1
      }
    } else {
      i += if count < 0 { -1 } else { 1 }
    }
  }
  if mut_values.is_empty() {
    ignore(store.del(ctx.db, [args[1]]))
  } else {
    store.set_data(ctx.db, args[1], MiniList(mut_values))
  }
  integer(removed)
}

///|
fn execute_hash(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let command = args[0].to_upper()
  if args.length() < 2 {
    return err("ERR wrong number of arguments")
  }
  store.prune_hash_fields(ctx.db, args[1])
  let hash = match store.data(ctx.db, args[1]) {
    Some(MiniHash(values)) => values
    _ => @hashmap.HashMap([])
  }
  match command {
    "HSET" => {
      if args.length() < 4 || (args.length() - 2) % 2 != 0 {
        return err("ERR wrong number of arguments")
      }
      let mut added = 0
      let mut i = 2
      while i < args.length() {
        if hash.get(args[i]) is None {
          added += 1
        }
        hash.set(args[i], args[i + 1])
        i += 2
      }
      store.set_data(ctx.db, args[1], MiniHash(hash))
      integer(added)
    }
    "HMSET" => {
      if args.length() < 4 || (args.length() - 2) % 2 != 0 {
        return err("ERR wrong number of arguments")
      }
      let mut i = 2
      while i < args.length() {
        hash.set(args[i], args[i + 1])
        i += 2
      }
      store.set_data(ctx.db, args[1], MiniHash(hash))
      simple("OK")
    }
    "HSETNX" => {
      if args.length() != 4 {
        return err("ERR wrong number of arguments")
      }
      if hash.get(args[2]) is Some(_) {
        integer(0)
      } else {
        hash.set(args[2], args[3])
        store.set_data(ctx.db, args[1], MiniHash(hash))
        integer(1)
      }
    }
    "HGET" =>
      if args.length() != 3 {
        err("ERR wrong number of arguments")
      } else {
        match hash.get(args[2]) {
          Some(value) => bulk(Some(value))
          None => bulk(None)
        }
      }
    "HMGET" => {
      let items : Array[@redis.RedisValue] = []
      for i in 2..<args.length() {
        items.push(bulk(hash.get(args[i])))
      }
      array(items)
    }
    "HSTRLEN" =>
      integer(
        hash
        .get(args[2])
        .map_or(0, value => @encoding/utf8.encode(value).length()),
      )
    "HINCRBY" | "HINCRBYFLOAT" => {
      if args.length() != 4 {
        return err("ERR wrong number of arguments")
      }
      let old = hash.get(args[2]).unwrap_or("0")
      if command == "HINCRBY" {
        match (parse_int(old), parse_int(args[3])) {
          (Some(a), Some(b)) => {
            let n = a + b
            hash.set(args[2], n.to_string())
            store.set_data(ctx.db, args[1], MiniHash(hash))
            integer(n)
          }
          _ => err("ERR value is not an integer")
        }
      } else {
        match (parse_double(old), parse_double(args[3])) {
          (Some(a), Some(b)) => {
            let n = a + b
            hash.set(args[2], n.to_string())
            store.set_data(ctx.db, args[1], MiniHash(hash))
            bulk(Some(n.to_string()))
          }
          _ => err("ERR value is not a float")
        }
      }
    }
    "HDEL" => {
      if args.length() < 3 {
        return err("ERR wrong number of arguments")
      }
      let mut removed = 0
      for i in 2..<args.length() {
        if hash.get(args[i]) is Some(_) {
          hash.remove(args[i])
          removed += 1
        }
      }
      if hash.is_empty() {
        ignore(store.del(ctx.db, [args[1]]))
      } else {
        store.set_data(ctx.db, args[1], MiniHash(hash))
      }
      integer(removed)
    }
    "HKEYS" => execute_hash_keys(hash)
    "HVALS" => execute_hash_vals(hash)
    "HGETALL" => execute_hash_all(hash)
    "HEXISTS" =>
      if args.length() == 3 {
        integer(if hash.get(args[2]) is Some(_) { 1 } else { 0 })
      } else {
        err("ERR wrong number of arguments")
      }
    "HLEN" => integer(hash.length())
    _ => err("ERR unknown hash command")
  }
}

///|
fn execute_hash_keys(
  hash : @hashmap.HashMap[String, String],
) -> @redis.RedisValue {
  let items : Array[@redis.RedisValue] = []
  for key in hash.keys() {
    items.push(bulk(Some(key)))
  }
  array(items)
}

///|
fn execute_hash_vals(
  hash : @hashmap.HashMap[String, String],
) -> @redis.RedisValue {
  let items : Array[@redis.RedisValue] = []
  for value in hash.values() {
    items.push(bulk(Some(value)))
  }
  array(items)
}

///|
fn execute_hash_all(
  hash : @hashmap.HashMap[String, String],
) -> @redis.RedisValue {
  let items : Array[@redis.RedisValue] = []
  for key in hash.keys() {
    match hash.get(key) {
      Some(value) => {
        items.push(bulk(Some(key)))
        items.push(bulk(Some(value)))
      }
      None => ()
    }
  }
  array(items)
}

///|
fn execute_set(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let command = args[0].to_upper()
  if args.length() < 2 {
    return err("ERR wrong number of arguments")
  }
  let set = match store.data(ctx.db, args[1]) {
    Some(MiniSet(values)) => values
    _ => @hashset.HashSet([])
  }
  match command {
    "SADD" => {
      if args.length() < 3 {
        return err("ERR wrong number of arguments")
      }
      let mut added = 0
      for i in 2..<args.length() {
        if !set.contains(args[i]) {
          set.insert(args[i])
          added += 1
        }
      }
      store.set_data(ctx.db, args[1], MiniSet(set))
      integer(added)
    }
    "SMISMEMBER" => {
      let items : Array[@redis.RedisValue] = []
      for i in 2..<args.length() {
        items.push(integer(if set.contains(args[i]) { 1 } else { 0 }))
      }
      array(items)
    }
    "SREM" => {
      if args.length() < 3 {
        return err("ERR wrong number of arguments")
      }
      let mut removed = 0
      for i in 2..<args.length() {
        if set.contains(args[i]) {
          set.remove(args[i])
          removed += 1
        }
      }
      if set.is_empty() {
        ignore(store.del(ctx.db, [args[1]]))
      } else {
        store.set_data(ctx.db, args[1], MiniSet(set))
      }
      integer(removed)
    }
    "SCARD" => integer(set.length())
    "SISMEMBER" =>
      if args.length() == 3 {
        integer(if set.contains(args[2]) { 1 } else { 0 })
      } else {
        err("ERR wrong number of arguments")
      }
    "SMEMBERS" => array(set.to_array().map(value => bulk(Some(value))))
    "SMOVE" => {
      if args.length() != 4 {
        return err("ERR wrong number of arguments")
      }
      if !set.contains(args[3]) {
        return integer(0)
      }
      set.remove(args[3])
      let destination = match store.data(ctx.db, args[2]) {
        Some(MiniSet(values)) => values
        _ => @hashset.HashSet([])
      }
      destination.insert(args[3])
      if set.is_empty() {
        ignore(store.del(ctx.db, [args[1]]))
      } else {
        store.set_data(ctx.db, args[1], MiniSet(set))
      }
      store.set_data(ctx.db, args[2], MiniSet(destination))
      integer(1)
    }
    "SUNION"
    | "SINTER"
    | "SDIFF"
    | "SUNIONSTORE"
    | "SINTERSTORE"
    | "SDIFFSTORE" => execute_set_algebra(store, ctx, args)
    "SPOP" | "SRANDMEMBER" => {
      let values = set.to_array()
      if values.is_empty() {
        return bulk(None)
      }
      let value = bulk(Some(values[0]))
      if command == "SPOP" {
        set.remove(values[0])
        if set.is_empty() {
          ignore(store.del(ctx.db, [args[1]]))
        } else {
          store.set_data(ctx.db, args[1], MiniSet(set))
        }
      }
      value
    }
    _ => err("ERR unknown set command")
  }
}

///|
fn execute_set_algebra(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let command = args[0].to_upper()
  let store_result = command.has_suffix("STORE")
  let destination = if store_result { args[1] } else { "" }
  let start = if store_result { 2 } else { 1 }
  if start >= args.length() {
    return err("ERR wrong number of arguments")
  }
  let first : Array[String] = match store.data(ctx.db, args[start]) {
    Some(MiniSet(values)) => values.to_array()
    _ => []
  }
  let result = @hashset.HashSet([])
  for value in first {
    let mut keep = true
    for i in (start + 1)..<args.length() {
      let other = match store.data(ctx.db, args[i]) {
        Some(MiniSet(values)) => values
        _ => @hashset.HashSet([])
      }
      let exists = other.contains(value)
      if (command.contains("INTER") && !exists) ||
        (command.contains("DIFF") && exists) {
        keep = false
      }
    }
    if keep {
      result.insert(value)
    }
  }
  if command.contains("UNION") {
    for i in (start + 1)..<args.length() {
      match store.data(ctx.db, args[i]) {
        Some(MiniSet(values)) =>
          for value in values.to_array() {
            result.insert(value)
          }
        _ => ()
      }
    }
  }
  if store_result {
    if result.is_empty() {
      ignore(store.del(ctx.db, [destination]))
    } else {
      store.set_data(ctx.db, destination, MiniSet(result))
    }
    integer(result.length())
  } else {
    array(result.to_array().map(value => bulk(Some(value))))
  }
}

///|
fn execute_zset(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let command = args[0].to_upper()
  if args.length() < 2 {
    return err("ERR wrong number of arguments")
  }
  let zset = match store.data(ctx.db, args[1]) {
    Some(MiniZSet(values)) => values
    _ => @hashmap.HashMap([])
  }
  match command {
    "ZADD" => {
      if args.length() < 4 || (args.length() - 2) % 2 != 0 {
        return err("ERR wrong number of arguments")
      }
      let mut added = 0
      let mut i = 2
      while i < args.length() {
        match parse_double(args[i]) {
          Some(score) => {
            if zset.get(args[i + 1]) is None {
              added += 1
            }
            zset.set(args[i + 1], score)
          }
          None => return err("ERR value is not a valid float")
        }
        i += 2
      }
      store.set_data(ctx.db, args[1], MiniZSet(zset))
      integer(added)
    }
    "ZREM" => {
      let mut removed = 0
      for i in 2..<args.length() {
        if zset.get(args[i]) is Some(_) {
          zset.remove(args[i])
          removed += 1
        }
      }
      if zset.is_empty() {
        ignore(store.del(ctx.db, [args[1]]))
      } else {
        store.set_data(ctx.db, args[1], MiniZSet(zset))
      }
      integer(removed)
    }
    "ZCARD" => integer(zset.length())
    "ZSCORE" =>
      if args.length() == 3 {
        match zset.get(args[2]) {
          Some(score) => bulk(Some(score.to_string()))
          None => bulk(None)
        }
      } else {
        err("ERR wrong number of arguments")
      }
    "ZRANK" => execute_zrank(zset, args)
    "ZREVRANK" => execute_zrank(zset, args, reverse=true)
    "ZRANGE" | "ZREVRANGE" => execute_zrange(zset, args)
    "ZINCRBY" => {
      if args.length() != 4 {
        return err("ERR wrong number of arguments")
      }
      match parse_double(args[2]) {
        None => err("ERR value is not a valid float")
        Some(increment) => {
          let name = args[3]
          let old = match zset.get(name) {
            Some(value) => value
            None => 0.0
          }
          let score = old + increment
          zset.set(name, score)
          store.set_data(ctx.db, args[1], MiniZSet(zset))
          bulk(Some(score.to_string()))
        }
      }
    }
    "ZMSCORE" =>
      array(
        args[2:]
        .to_owned()
        .map(name => bulk(zset.get(name).map(value => value.to_string()))),
      )
    "ZCOUNT" => {
      if args.length() != 4 {
        return err("ERR wrong number of arguments")
      }
      integer(
        zset_sorted(zset)
        .filter(entry => score_in_range(entry.1, args[2], args[3]))
        .length(),
      )
    }
    "ZPOPMIN" | "ZPOPMAX" => {
      let sorted_entries = zset_sorted(zset)
      let entries = if command == "ZPOPMAX" {
        sorted_entries.rev()
      } else {
        sorted_entries
      }
      let count = if args.length() >= 3 {
        parse_int(args[2]).unwrap_or(1)
      } else {
        1
      }
      let out : Array[@redis.RedisValue] = []
      for entry in entries[:count.min(entries.length())] {
        zset.remove(entry.0)
        out.push(bulk(Some(entry.0)))
        out.push(bulk(Some(entry.1.to_string())))
      }
      if zset.is_empty() {
        ignore(store.del(ctx.db, [args[1]]))
      } else {
        store.set_data(ctx.db, args[1], MiniZSet(zset))
      }
      array(out)
    }
    "ZRANDMEMBER" => bulk(zset.keys().next())
    "ZREMRANGEBYRANK" => {
      let sorted = zset_sorted(zset)
      let start = normalize_list_index(
        parse_int(args[2]).unwrap_or(0),
        sorted.length(),
      )
      let end = normalize_list_index(
        parse_int(args[3]).unwrap_or(-1),
        sorted.length(),
      )
      let mut removed = 0
      if start <= end {
        let stop = end + 1
        for index in start..<stop {
          let entry = sorted[index]
          zset.remove(entry.0)
          removed += 1
        }
      }
      if zset.is_empty() {
        ignore(store.del(ctx.db, [args[1]]))
      } else {
        store.set_data(ctx.db, args[1], MiniZSet(zset))
      }
      integer(removed)
    }
    "ZREMRANGEBYSCORE" => {
      let sorted = zset_sorted(zset)
      let mut removed = 0
      for entry in sorted {
        if score_in_range(entry.1, args[2], args[3]) {
          zset.remove(entry.0)
          removed += 1
        }
      }
      if zset.is_empty() {
        ignore(store.del(ctx.db, [args[1]]))
      } else {
        store.set_data(ctx.db, args[1], MiniZSet(zset))
      }
      integer(removed)
    }
    _ => err("ERR unknown sorted set command")
  }
}

///|
fn zset_sorted(
  zset : @hashmap.HashMap[String, Double],
) -> Array[(String, Double)] {
  let entries : Array[(String, Double)] = []
  for name in zset.keys() {
    match zset.get(name) {
      Some(score) => entries.push((name, score))
      None => ()
    }
  }
  entries.sort_by(fn(a, b) {
    if a.1 != b.1 {
      if a.1 < b.1 {
        -1
      } else {
        1
      }
    } else if a.0 < b.0 {
      -1
    } else if a.0 > b.0 {
      1
    } else {
      0
    }
  })
  entries
}

///|
fn execute_zrank(
  zset : @hashmap.HashMap[String, Double],
  args : Array[String],
  reverse~ : Bool = false,
) -> @redis.RedisValue {
  if args.length() != 3 {
    return err("ERR wrong number of arguments")
  }
  let sorted_entries = zset_sorted(zset)
  let entries = if reverse { sorted_entries.rev() } else { sorted_entries }
  let mut i = 0
  while i < entries.length() {
    if entries[i].0 == args[2] {
      return integer(i)
    }
    i += 1
  }
  bulk(None)
}

///|
fn score_in_range(score : Double, min : String, max : String) -> Bool {
  let min_exclusive = min.has_prefix("(")
  let max_exclusive = max.has_prefix("(")
  let min_value = parse_double(
    if min_exclusive {
      min[1:].to_owned()
    } else {
      min
    },
  ).unwrap_or(-1.0e300)
  let max_value = parse_double(
    if max_exclusive {
      max[1:].to_owned()
    } else {
      max
    },
  ).unwrap_or(1.0e300)
  (if min_exclusive { score > min_value } else { score >= min_value }) &&
  (if max_exclusive { score < max_value } else { score <= max_value })
}

///|
fn stream_entries(value : MiniData?) -> Array[(String, Array[String])] {
  match value {
    Some(MiniStream(entries)) => entries
    _ => []
  }
}

///|
fn stream_message(entry : (String, Array[String])) -> @redis.RedisValue {
  array([bulk(Some(entry.0)), array(entry.1.map(value => bulk(Some(value))))])
}

///|
fn stream_id_compare(left : String, right : String) -> Int32 {
  if left == right {
    0
  } else if left < right {
    -1
  } else {
    1
  }
}

///|
fn execute_stream(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let command = args[0].to_upper()
  if command == "XGROUP" {
    return execute_xgroup(store, ctx, args)
  }
  if command == "XINFO" {
    return execute_xinfo(store, ctx, args)
  }
  if args.length() < 2 {
    return err("ERR wrong number of arguments")
  }
  let key = if command == "XREAD" { "" } else { args[1] }
  let mut entries = stream_entries(
    if key == "" {
      None
    } else {
      store.data(ctx.db, key)
    },
  )
  match command {
    "XADD" => {
      if args.length() < 5 || (args.length() - 3) % 2 != 0 {
        return err("ERR wrong number of arguments")
      }
      let mut id = args[2]
      if id == "*" {
        id = @async.now().to_string() + "-0"
      }
      let fields = args[3:].to_owned()
      entries.push((id, fields))
      entries.sort_by(fn(a, b) { stream_id_compare(a.0, b.0) })
      store.set_data(ctx.db, key, MiniStream(entries))
      bulk(Some(id))
    }
    "XLEN" => integer(entries.length())
    "XRANGE" | "XREVRANGE" => {
      if args.length() < 4 {
        return err("ERR wrong number of arguments")
      }
      let start = if command == "XRANGE" { args[2] } else { args[3] }
      let end = if command == "XRANGE" { args[3] } else { args[2] }
      let mut selected : Array[(String, Array[String])] = []
      for entry in entries {
        if (start == "-" || stream_id_compare(entry.0, start) >= 0) &&
          (end == "+" || stream_id_compare(entry.0, end) <= 0) {
          selected.push(entry)
        }
      }
      if command == "XREVRANGE" {
        selected = selected.rev()
      }
      let mut count = selected.length()
      if args.length() >= 6 && args[4].to_upper() == "COUNT" {
        count = parse_int(args[5]).unwrap_or(count).min(count)
      }
      array(selected[:count].map(stream_message))
    }
    "XREAD" => {
      let mut streams_at = args.length()
      for index in 0..<args.length() {
        if args[index].to_upper() == "STREAMS" {
          streams_at = index
          break
        }
      }
      if streams_at >= args.length() {
        return err("ERR syntax error")
      }
      let split = streams_at + (args.length() - streams_at) / 2
      let out : Array[@redis.RedisValue] = []
      for index in (streams_at + 1)..<split {
        let stream_key = args[index]
        let id = args[split + index - streams_at - 1]
        let messages = stream_entries(store.data(ctx.db, stream_key)).filter(entry => {
          stream_id_compare(entry.0, id) > 0
        })
        if !messages.is_empty() {
          out.push(
            array([bulk(Some(stream_key)), array(messages.map(stream_message))]),
          )
        }
      }
      array(out)
    }
    "XDEL" => {
      let ids = args[2:].to_owned()
      let before = entries.length()
      entries = entries.filter(entry => !ids.contains(entry.0))
      if entries.is_empty() {
        ignore(store.del(ctx.db, [key]))
      } else {
        store.set_data(ctx.db, key, MiniStream(entries))
      }
      integer(before - entries.length())
    }
    "XTRIM" => {
      let threshold = parse_int(args.last().unwrap_or("0")).unwrap_or(0).max(0)
      let removed = (entries.length() - threshold).max(0)
      if removed > 0 {
        entries = entries[removed:].to_owned()
        store.set_data(ctx.db, key, MiniStream(entries))
      }
      integer(removed)
    }
    "XACK" => integer(0)
    "XPENDING" => array([integer(0), bulk(None), bulk(None), array([])])
    "XCLAIM" => array([])
    "XAUTOCLAIM" => array([bulk(Some("0-0")), array([]), array([])])
    _ => err("ERR unknown stream command")
  }
}

///|
fn execute_xgroup(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() < 3 {
    return err("ERR wrong number of arguments")
  }
  match args[1].to_upper() {
    "CREATE" => {
      if args.length() < 5 {
        return err("ERR wrong number of arguments")
      }
      if store.data(ctx.db, args[2]) is None && args.contains("MKSTREAM") {
        store.set_data(ctx.db, args[2], MiniStream([]))
      }
      if store.data(ctx.db, args[2]) is None {
        err("ERR no such key")
      } else {
        simple("OK")
      }
    }
    "DESTROY" => integer(1)
    "CREATECONSUMER" => integer(1)
    "DELCONSUMER" => integer(0)
    "SETID" => simple("OK")
    _ => err("ERR unknown XGROUP subcommand")
  }
}

///|
fn execute_xinfo(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() < 3 {
    return err("ERR wrong number of arguments")
  }
  match args[1].to_upper() {
    "STREAM" => {
      let entries = stream_entries(store.data(ctx.db, args[2]))
      let first = entries.get(0).map(stream_message).unwrap_or(array([]))
      let last = entries
        .get(entries.length() - 1)
        .map(stream_message)
        .unwrap_or(array([]))
      let last_id = entries.get(entries.length() - 1).map(entry => entry.0)
      array([
        bulk(Some("length")),
        integer(entries.length()),
        bulk(Some("last-generated-id")),
        bulk(last_id),
        bulk(Some("first-entry")),
        first,
        bulk(Some("last-entry")),
        last,
      ])
    }
    "GROUPS" | "CONSUMERS" => array([])
    _ => err("ERR unknown XINFO subcommand")
  }
}

///|
fn execute_subscribe(
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let items : Array[@redis.RedisValue] = []
  let kind = if args[0].to_upper() == "SUBSCRIBE" {
    "subscribe"
  } else {
    "psubscribe"
  }
  for channel in args[1:] {
    ctx.subscriptions.insert(channel)
    items.push(
      array([
        bulk(Some(kind)),
        bulk(Some(channel)),
        integer(ctx.subscriptions.length()),
      ]),
    )
  }
  array(items)
}

///|
fn execute_unsubscribe(
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() == 1 {
    ctx.subscriptions.clear()
    return array([array([bulk(Some("unsubscribe")), bulk(None), integer(0)])])
  }
  let items : Array[@redis.RedisValue] = []
  for channel in args[1:] {
    ctx.subscriptions.remove(channel)
    items.push(
      array([
        bulk(Some("unsubscribe")),
        bulk(Some(channel)),
        integer(ctx.subscriptions.length()),
      ]),
    )
  }
  array(items)
}

///|
fn execute_pubsub(ctx : MiniContext, args : Array[String]) -> @redis.RedisValue {
  if args.length() < 2 {
    return err("ERR wrong number of arguments")
  }
  match args[1].to_upper() {
    "NUMPAT" => integer(0)
    "CHANNELS" | "SHARDCHANNELS" => {
      let pattern = if args.length() >= 3 { args[2] } else { "*" }
      let out : Array[@redis.RedisValue] = []
      for ch in ctx.subscriptions {
        if glob_match(pattern, ch) {
          out.push(bulk(Some(ch)))
        }
      }
      array(out)
    }
    "NUMSUB" | "SHARDNUMSUB" => {
      let out : Array[@redis.RedisValue] = []
      for ch in args[2:] {
        out.push(bulk(Some(ch)))
        out.push(integer(if ctx.subscriptions.contains(ch) { 1 } else { 0 }))
      }
      array(out)
    }
    _ => array([])
  }
}

///|
fn execute_zrange(
  zset : @hashmap.HashMap[String, Double],
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() < 4 {
    return err("ERR wrong number of arguments")
  }
  let sorted = zset_sorted(zset)
  let entries = if args[0].to_upper() == "ZREVRANGE" {
    let reversed : Array[(String, Double)] = []
    let mut i = sorted.length() - 1
    while i >= 0 {
      reversed.push(sorted[i])
      i -= 1
    }
    reversed
  } else {
    sorted
  }
  let mut start = parse_int(args[2]).unwrap_or(0)
  let mut end = parse_int(args[3]).unwrap_or(0)
  if start < 0 {
    start = entries.length() + start
  }
  if end < 0 {
    end = entries.length() + end
  }
  if end >= entries.length() {
    end = entries.length() - 1
  }
  let items : Array[@redis.RedisValue] = []
  let mut i = start
  while i <= end && i >= 0 && i < entries.length() {
    items.push(bulk(Some(entries[i].0)))
    if args.length() >= 5 && args[4].to_upper() == "WITHSCORES" {
      items.push(bulk(Some(entries[i].1.to_string())))
    }
    i += 1
  }
  array(items)
}

///|
fn execute_ttl(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let command = args[0].to_upper()
  if args.length() < 2 {
    return err("ERR wrong number of arguments")
  }
  match command {
    "EXPIRE" | "PEXPIRE" => {
      if args.length() != 3 {
        return err("ERR wrong number of arguments")
      }
      match parse_int(args[2]) {
        Some(value) => {
          let milliseconds = if command == "EXPIRE" {
            value.to_int64() * 1000
          } else {
            value.to_int64()
          }
          integer(store.expire(ctx.db, args[1], milliseconds))
        }
        None => err("ERR value is not an integer or out of range")
      }
    }
    "EXPIREAT" | "PEXPIREAT" => {
      if args.length() != 3 {
        return err("ERR wrong number of arguments")
      }
      match parse_int64(args[2]) {
        Some(timestamp) => {
          let deadline_ms = if command == "EXPIREAT" {
            timestamp * 1000
          } else {
            timestamp
          }
          integer(store.expire_at(ctx.db, args[1], deadline_ms))
        }
        None => err("ERR value is not an integer or out of range")
      }
    }
    "TTL" => {
      let value = store.ttl(ctx.db, args[1])
      integer(if value >= -1 { value.to_int() } else { -2 })
    }
    "PTTL" => integer(store.pttl(ctx.db, args[1]).to_int())
    "EXPIRETIME" | "PEXPIRETIME" =>
      integer(
        store.expiretime(ctx.db, args[1], command == "PEXPIRETIME").to_int(),
      )
    "PERSIST" => integer(store.persist(ctx.db, args[1]))
    _ => err("ERR unknown ttl command")
  }
}
