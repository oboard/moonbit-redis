// ============ 哈希命令 ============

///|
pub async fn Client::hset(
  self : Client,
  key : String,
  field : String,
  value : String,
) -> RedisInt {
  self.send(["HSET", key, field, value]).to_int()
}

///|
pub async fn Client::hget(
  self : Client,
  key : String,
  field : String,
) -> RedisString {
  self.send(["HGET", key, field]).to_string()
}

///|
pub async fn Client::hdel(
  self : Client,
  key : String,
  fields : Array[String],
) -> RedisInt {
  let args = ["HDEL", key, ..fields]
  self.send(args).to_int()
}

///|
pub async fn Client::hkeys(self : Client, key : String) -> RedisArray {
  self.send(["HKEYS", key]).to_array()
}

///|
pub async fn Client::hvals(self : Client, key : String) -> RedisArray {
  self.send(["HVALS", key]).to_array()
}

///|
pub async fn Client::hgetall(self : Client, key : String) -> RedisHash {
  let redis_value = self.send(["HGETALL", key])
  match redis_value.to_array() {
    Ok(arr) => {
      // 将平坦数组转换为键值对
      let pairs = Map([], capacity=arr.length() / 2)
      let mut i = 0
      while i < arr.length() - 1 {
        pairs.set(arr[i], arr[i + 1])
        i = i + 2
      }
      Ok(pairs)
    }
    Err(e) => Err(e)
  }
}

///|
pub async fn Client::hexists(
  self : Client,
  key : String,
  field : String,
) -> RedisBool {
  self.send(["HEXISTS", key, field]).to_bool()
}

///|
pub async fn Client::hlen(self : Client, key : String) -> RedisInt {
  self.send(["HLEN", key]).to_int()
}

///|
pub async fn Client::hmget(
  self : Client,
  key : String,
  fields : Array[String],
) -> RedisArray {
  let args = ["HMGET", key, ..fields]
  self.send(args).to_array()
}

///|
pub async fn Client::hmset(
  self : Client,
  key : String,
  field_values : Map[String, String],
) -> RedisString {
  let args = ["HMSET", key]
  for k, v in field_values.iter2() {
    args.push(k)
    args.push(v)
  }
  self.send(args).to_string()
}

///|
pub async fn Client::hsetnx(
  self : Client,
  key : String,
  field : String,
  value : String,
) -> RedisInt {
  self.send(["HSETNX", key, field, value]).to_int()
}

///|
pub async fn Client::hstrlen(
  self : Client,
  key : String,
  field : String,
) -> RedisInt {
  self.send(["HSTRLEN", key, field]).to_int()
}

///|
pub async fn Client::hincrby(
  self : Client,
  key : String,
  field : String,
  increment : Int32,
) -> RedisInt {
  self.send(["HINCRBY", key, field, increment.to_string()]).to_int()
}

///|
pub async fn Client::hincrbyfloat(
  self : Client,
  key : String,
  field : String,
  increment : String,
) -> RedisString {
  self.send(["HINCRBYFLOAT", key, field, increment]).to_string()
}

///|
pub async fn Client::hrandfield(
  self : Client,
  key : String,
  count? : Int32,
  withvalues~ : Bool = false,
) -> RedisValue {
  let args = ["HRANDFIELD", key]
  if count is Some(c) {
    args.push(c.to_string())
    if withvalues {
      args.push("WITHVALUES")
    }
  }
  self.send(args)
}

///|
pub async fn Client::hscan(
  self : Client,
  key : String,
  cursor : Int32,
  match_pattern? : String,
  count? : Int32,
  novalues~ : Bool = false,
) -> RedisArray {
  let args = ["HSCAN", key, cursor.to_string()]
  if match_pattern is Some(m) {
    args.push("MATCH")
    args.push(m)
  }
  if count is Some(c) {
    args.push("COUNT")
    args.push(c.to_string())
  }
  if novalues {
    args.push("NOVALUES")
  }
  self.send(args).to_array()
}

///|
pub async fn Client::hgetdel(
  self : Client,
  key : String,
  fields : Array[String],
) -> RedisArray {
  let args = ["HGETDEL", key, "FIELDS", fields.length().to_string(), ..fields]
  self.send(args).to_array()
}

///|
pub async fn Client::hgetex(
  self : Client,
  key : String,
  fields : Array[String],
  expiration? : SetExpiration,
  persist~ : Bool = false,
) -> RedisArray {
  let args = ["HGETEX", key]
  if expiration is Some(exp) {
    match exp {
      EX(seconds) => {
        args.push("EX")
        args.push(seconds.to_string())
      }
      PX(milliseconds) => {
        args.push("PX")
        args.push(milliseconds.to_string())
      }
      EXAT(timestamp) => {
        args.push("EXAT")
        args.push(timestamp.to_string())
      }
      PXAT(timestamp) => {
        args.push("PXAT")
        args.push(timestamp.to_string())
      }
      KEEPTTL => ()
    }
  } else if persist {
    args.push("PERSIST")
  }
  args.push("FIELDS")
  args.push(fields.length().to_string())
  args.append(fields)
  self.send(args).to_array()
}

///|
pub async fn Client::hsetex(
  self : Client,
  key : String,
  field_values : Map[String, String],
  condition? : String,
  expiration? : SetExpiration,
) -> RedisInt {
  let args = ["HSETEX", key]
  if condition is Some(cond) {
    args.push(cond)
  }
  if expiration is Some(exp) {
    match exp {
      EX(seconds) => {
        args.push("EX")
        args.push(seconds.to_string())
      }
      PX(milliseconds) => {
        args.push("PX")
        args.push(milliseconds.to_string())
      }
      EXAT(timestamp) => {
        args.push("EXAT")
        args.push(timestamp.to_string())
      }
      PXAT(timestamp) => {
        args.push("PXAT")
        args.push(timestamp.to_string())
      }
      KEEPTTL => args.push("KEEPTTL")
    }
  }
  args.push("FIELDS")
  args.push(field_values.length().to_string())
  for k, v in field_values.iter2() {
    args.push(k)
    args.push(v)
  }
  self.send(args).to_int()
}

///|
pub async fn Client::hexpire(
  self : Client,
  key : String,
  seconds : Int32,
  fields : Array[String],
  condition? : String,
) -> RedisArray {
  let args = ["HEXPIRE", key, seconds.to_string()]
  if condition is Some(cond) {
    args.push(cond)
  }
  args.push("FIELDS")
  args.push(fields.length().to_string())
  args.append(fields)
  self.send(args).to_array()
}

///|
pub async fn Client::hexpireat(
  self : Client,
  key : String,
  timestamp : Int64,
  fields : Array[String],
  condition? : String,
) -> RedisArray {
  let args = ["HEXPIREAT", key, timestamp.to_string()]
  if condition is Some(cond) {
    args.push(cond)
  }
  args.push("FIELDS")
  args.push(fields.length().to_string())
  args.append(fields)
  self.send(args).to_array()
}

///|
pub async fn Client::hexpiretime(
  self : Client,
  key : String,
  fields : Array[String],
) -> RedisArray {
  let args = [
    "HEXPIRETIME",
    key,
    "FIELDS",
    fields.length().to_string(),
    ..fields,
  ]
  self.send(args).to_array()
}

///|
pub async fn Client::hpexpire(
  self : Client,
  key : String,
  milliseconds : Int64,
  fields : Array[String],
  condition? : String,
) -> RedisArray {
  let args = ["HPEXPIRE", key, milliseconds.to_string()]
  if condition is Some(cond) {
    args.push(cond)
  }
  args.push("FIELDS")
  args.push(fields.length().to_string())
  args.append(fields)
  self.send(args).to_array()
}

///|
pub async fn Client::hpexpireat(
  self : Client,
  key : String,
  timestamp_ms : Int64,
  fields : Array[String],
  condition? : String,
) -> RedisArray {
  let args = ["HPEXPIREAT", key, timestamp_ms.to_string()]
  if condition is Some(cond) {
    args.push(cond)
  }
  args.push("FIELDS")
  args.push(fields.length().to_string())
  args.append(fields)
  self.send(args).to_array()
}

///|
pub async fn Client::hpexpiretime(
  self : Client,
  key : String,
  fields : Array[String],
) -> RedisArray {
  let args = [
    "HPEXPIRETIME",
    key,
    "FIELDS",
    fields.length().to_string(),
    ..fields,
  ]
  self.send(args).to_array()
}

///|
pub async fn Client::httl(
  self : Client,
  key : String,
  fields : Array[String],
) -> RedisArray {
  let args = ["HTTL", key, "FIELDS", fields.length().to_string(), ..fields]
  self.send(args).to_array()
}

///|
pub async fn Client::hpttl(
  self : Client,
  key : String,
  fields : Array[String],
) -> RedisArray {
  let args = ["HPTTL", key, "FIELDS", fields.length().to_string(), ..fields]
  self.send(args).to_array()
}

///|
pub async fn Client::hpersist(
  self : Client,
  key : String,
  fields : Array[String],
) -> RedisArray {
  let args = ["HPERSIST", key, "FIELDS", fields.length().to_string(), ..fields]
  self.send(args).to_array()
}
