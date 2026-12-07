// ============ 字符串命令 ============

///|
pub async fn Client::ping(self : Client) -> RedisString {
  self.send(["PING"]).to_string()
}

///|
/// SET 命令的条件选项
pub(all) enum SetCondition {
  /// 仅当键不存在时设置
  NX
  /// 仅当键存在时设置
  XX
  /// 仅当值等于比较值时设置
  IFEQ(String)
}

///|
/// SET 命令的过期时间选项
pub(all) enum SetExpiration {
  /// 以秒为单位设置过期时间
  EX(Int32)
  /// 以毫秒为单位设置过期时间
  PX(Int32)
  /// 设置过期时间为 Unix 时间戳（秒）
  EXAT(Int32)
  /// 设置过期时间为 Unix 时间戳（毫秒）
  PXAT(Int32)
  /// 保持现有的 TTL
  KEEPTTL
}

///|
/// 基本的 SET 命令
pub async fn Client::set(
  self : Client,
  key : String,
  value : String,
  condition? : SetCondition,
  get~ : Bool = false,
  expiration? : SetExpiration,
) -> RedisString {
  let args = ["SET", key, value]

  // 添加条件选项
  if condition is Some(cond) {
    match cond {
      NX => args.push("NX")
      XX => args.push("XX")
      IFEQ(comparison) => {
        args.push("IFEQ")
        args.push(comparison)
      }
    }
  }

  // 添加 GET 选项
  if get == true {
    args.push("GET")
  }

  // 添加过期时间选项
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
  self.send(args).to_string()
}

///|
pub async fn Client::get(self : Client, key : String) -> RedisString {
  self.send(["GET", key]).to_string()
}

///|
pub async fn Client::append(
  self : Client,
  key : String,
  value : String,
) -> RedisInt {
  self.send(["APPEND", key, value]).to_int()
}

///|
pub async fn Client::strlen(self : Client, key : String) -> RedisInt {
  self.send(["STRLEN", key]).to_int()
}

///|
pub async fn Client::incr(self : Client, key : String) -> RedisInt {
  self.send(["INCR", key]).to_int()
}

///|
pub async fn Client::decr(self : Client, key : String) -> RedisInt {
  self.send(["DECR", key]).to_int()
}

///|
pub async fn Client::incrby(
  self : Client,
  key : String,
  increment : String,
) -> RedisInt {
  self.send(["INCRBY", key, increment]).to_int()
}

///|
pub async fn Client::decrby(
  self : Client,
  key : String,
  decrement : String,
) -> RedisInt {
  self.send(["DECRBY", key, decrement]).to_int()
}

///|
pub async fn Client::incrbyfloat(
  self : Client,
  key : String,
  increment : String,
) -> RedisString {
  self.send(["INCRBYFLOAT", key, increment]).to_string()
}

///|
pub async fn Client::getrange(
  self : Client,
  key : String,
  start : String,
  end : String,
) -> RedisString {
  self.send(["GETRANGE", key, start, end]).to_string()
}

///|
pub async fn Client::setrange(
  self : Client,
  key : String,
  offset : String,
  value : String,
) -> RedisInt {
  self.send(["SETRANGE", key, offset, value]).to_int()
}

///|
pub async fn Client::getset(
  self : Client,
  key : String,
  value : String,
) -> RedisString {
  self.send(["GETSET", key, value]).to_string()
}

///|
pub async fn Client::getdel(self : Client, key : String) -> RedisString {
  self.send(["GETDEL", key]).to_string()
}

///|
pub async fn Client::getex(
  self : Client,
  key : String,
  ex : String,
) -> RedisString {
  self.send(["GETEX", key, "EX", ex]).to_string()
}

///|
pub async fn Client::setex(
  self : Client,
  key : String,
  seconds : String,
  value : String,
) -> RedisString {
  self.send(["SETEX", key, seconds, value]).to_string()
}

///|
pub async fn Client::psetex(
  self : Client,
  key : String,
  milliseconds : String,
  value : String,
) -> RedisString {
  self.send(["PSETEX", key, milliseconds, value]).to_string()
}

///|
pub async fn Client::setnx(
  self : Client,
  key : String,
  value : String,
) -> RedisInt {
  self.send(["SETNX", key, value]).to_int()
}

///|
pub async fn Client::mset(
  self : Client,
  key_values : Map[String, String],
) -> RedisString {
  let arr : Array[String] = []
  for k, v in key_values.iter2() {
    arr.push(k)
    arr.push(v)
  }
  let args = ["MSET", ..arr]
  self.send(args).to_string()
}

///|
pub async fn Client::mget(self : Client, keys : Array[String]) -> RedisArray {
  let args = ["MGET", ..keys]
  self.send(args).to_array()
}

///|
pub async fn Client::msetnx(
  self : Client,
  key_values : Map[String, String],
) -> RedisInt {
  let arr : Array[String] = []
  for k, v in key_values.iter2() {
    arr.push(k)
    arr.push(v)
  }
  let args = ["MSETNX", ..arr]
  self.send(args).to_int()
}

///|
pub async fn Client::substr(
  self : Client,
  key : String,
  start : Int32,
  end : Int32,
) -> RedisString {
  self.send(["SUBSTR", key, start.to_string(), end.to_string()]).to_string()
}

///|
pub async fn Client::lcs(
  self : Client,
  key1 : String,
  key2 : String,
  len~ : Bool = false,
  idx~ : Bool = false,
  minmatchlen? : Int32,
  withmatchlen~ : Bool = false,
) -> RedisValue {
  let args = ["LCS", key1, key2]
  if len {
    args.push("LEN")
  }
  if idx {
    args.push("IDX")
  }
  if minmatchlen is Some(m) {
    args.push("MINMATCHLEN")
    args.push(m.to_string())
  }
  if withmatchlen {
    args.push("WITHMATCHLEN")
  }
  self.send(args)
}
