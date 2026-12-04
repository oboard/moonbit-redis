// ============ 有序集合命令 ============

///|
pub(all) struct ZAddMember {
  score : String
  value : String
}

///|
pub async fn Client::zadd(
  self : Client,
  key : String,
  zadd_members : Array[ZAddMember],
) -> RedisInt {
  let args : Array[String] = Array(capacity=2 + zadd_members.length() * 2)
  args.push("ZADD")
  args.push(key)
  for zadd_member in zadd_members {
    args.push(zadd_member.score)
    args.push(zadd_member.value)
  }
  self.send(args).to_int()
}

///|
pub async fn Client::zrem(
  self : Client,
  key : String,
  members : Array[String],
) -> RedisInt {
  let args = ["ZREM", key, ..members]
  self.send(args).to_int()
}

///|
pub async fn Client::zrange(
  self : Client,
  key : String,
  start~ : String,
  stop~ : String,
) -> RedisArray {
  self.send(["ZRANGE", key, start, stop]).to_array()
}

///|
pub async fn Client::zrangebyscore(
  self : Client,
  key : String,
  min~ : String,
  max~ : String,
) -> RedisArray {
  self.send(["ZRANGEBYSCORE", key, min, max]).to_array()
}

///|
pub async fn Client::zrangebylex(
  self : Client,
  key : String,
  min~ : String,
  max~ : String,
) -> RedisArray {
  self.send(["ZRANGEBYLEX", key, min, max]).to_array()
}

///|
pub async fn Client::zrevrange(
  self : Client,
  key : String,
  start~ : String,
  stop~ : String,
) -> RedisArray {
  self.send(["ZREVRANGE", key, start, stop]).to_array()
}

///|
pub async fn Client::zrevrangebyscore(
  self : Client,
  key : String,
  max~ : String,
  min~ : String,
) -> RedisArray {
  self.send(["ZREVRANGEBYSCORE", key, max, min]).to_array()
}

///|
pub async fn Client::zrevrangebylex(
  self : Client,
  key : String,
  max~ : String,
  min~ : String,
) -> RedisArray {
  self.send(["ZREVRANGEBYLEX", key, max, min]).to_array()
}

///|
pub async fn Client::zrangestore(
  self : Client,
  dst : String,
  src : String,
  min~ : String,
  max~ : String,
) -> RedisInt {
  self.send(["ZRANGESTORE", dst, src, min, max]).to_int()
}

///|
pub async fn Client::zscore(
  self : Client,
  key : String,
  value : String,
) -> RedisString {
  self.send(["ZSCORE", key, value]).to_string()
}

///|
pub async fn Client::zmscore(
  self : Client,
  key : String,
  members : Array[String],
) -> RedisArray {
  let args = ["ZMSCORE", key, ..members]
  self.send(args).to_array()
}

///|
pub async fn Client::zcard(self : Client, key : String) -> RedisInt {
  self.send(["ZCARD", key]).to_int()
}

///|
pub async fn Client::zcount(
  self : Client,
  key : String,
  min~ : String,
  max~ : String,
) -> RedisInt {
  self.send(["ZCOUNT", key, min, max]).to_int()
}

///|
pub async fn Client::zlexcount(
  self : Client,
  key : String,
  min~ : String,
  max~ : String,
) -> RedisInt {
  self.send(["ZLEXCOUNT", key, min, max]).to_int()
}

///|
pub async fn Client::zrank(
  self : Client,
  key : String,
  value : String,
) -> RedisInt {
  self.send(["ZRANK", key, value]).to_int()
}

///|
pub async fn Client::zrevrank(
  self : Client,
  key : String,
  value : String,
) -> RedisInt {
  self.send(["ZREVRANK", key, value]).to_int()
}

///|
pub async fn Client::zincrby(
  self : Client,
  key : String,
  increment~ : String,
  value~ : String,
) -> RedisString {
  self.send(["ZINCRBY", key, increment, value]).to_string()
}

///|
pub async fn Client::zpopmax(self : Client, key : String) -> RedisString {
  self.send(["ZPOPMAX", key]).to_string()
}

///|
pub async fn Client::zpopmin(self : Client, key : String) -> RedisString {
  self.send(["ZPOPMIN", key]).to_string()
}

///|
pub async fn Client::bzpopmax(
  self : Client,
  keys : Array[String],
  timeout : String,
) -> RedisString {
  let args = ["BZPOPMAX", ..keys, timeout]
  self.send(args).to_string()
}

///|
pub async fn Client::bzpopmin(
  self : Client,
  keys : Array[String],
  timeout : String,
) -> RedisString {
  let args = ["BZPOPMIN", ..keys, timeout]
  self.send(args).to_string()
}

///|
pub async fn Client::zrandmember(self : Client, key : String) -> RedisString {
  self.send(["ZRANDMEMBER", key]).to_string()
}

///|
pub async fn Client::zremrangebyrank(
  self : Client,
  key : String,
  start : String,
  stop : String,
) -> RedisInt {
  self.send(["ZREMRANGEBYRANK", key, start, stop]).to_int()
}

///|
pub async fn Client::zremrangebyscore(
  self : Client,
  key : String,
  min : String,
  max : String,
) -> RedisInt {
  self.send(["ZREMRANGEBYSCORE", key, min, max]).to_int()
}

///|
pub async fn Client::zremrangebylex(
  self : Client,
  key : String,
  min : String,
  max : String,
) -> RedisInt {
  self.send(["ZREMRANGEBYLEX", key, min, max]).to_int()
}

///|
pub async fn Client::zunion(
  self : Client,
  numkeys : String,
  keys : Array[String],
) -> RedisArray {
  let args = ["ZUNION", numkeys, ..keys]
  self.send(args).to_array()
}

///|
pub async fn Client::zunionstore(
  self : Client,
  destination : String,
  numkeys : String,
  keys : Array[String],
) -> RedisInt {
  let args = ["ZUNIONSTORE", destination, numkeys, ..keys]
  self.send(args).to_int()
}

///|
pub async fn Client::zinter(
  self : Client,
  numkeys : String,
  keys : Array[String],
) -> RedisArray {
  let args = ["ZINTER", numkeys, ..keys]
  self.send(args).to_array()
}

///|
pub async fn Client::zintercard(
  self : Client,
  numkeys : String,
  keys : Array[String],
) -> RedisInt {
  let args = ["ZINTERCARD", numkeys, ..keys]
  self.send(args).to_int()
}

///|
pub async fn Client::zinterstore(
  self : Client,
  destination : String,
  numkeys : String,
  keys : Array[String],
) -> RedisInt {
  let args = ["ZINTERSTORE", destination, numkeys, ..keys]
  self.send(args).to_int()
}

///|
pub async fn Client::zdiff(
  self : Client,
  numkeys : String,
  keys : Array[String],
) -> RedisArray {
  let args = ["ZDIFF", numkeys, ..keys]
  self.send(args).to_array()
}

///|
pub async fn Client::zdiffstore(
  self : Client,
  destination : String,
  numkeys : String,
  keys : Array[String],
) -> RedisInt {
  let args = ["ZDIFFSTORE", destination, numkeys, ..keys]
  self.send(args).to_int()
}

///|
pub async fn Client::zmpop(
  self : Client,
  numkeys : String,
  keys : Array[String],
  value : String,
) -> RedisArray {
  let args = ["ZMPOP", numkeys, ..keys, value]
  self.send(args).to_array()
}

///|
pub async fn Client::bzmpop(
  self : Client,
  timeout : String,
  numkeys : String,
  keys : Array[String],
  where_ : String,
  count : String?, // optional COUNT argument
) -> RedisArray {
  let args = match count {
    Some(c) => ["BZMPOP", timeout, numkeys, ..keys, where_, "COUNT", c]
    None => ["BZMPOP", timeout, numkeys, ..keys, where_]
  }
  self.send(args).to_array()
}

///|
pub async fn Client::zscan(
  self : Client,
  key : String,
  cursor : String,
) -> RedisArray {
  self.send(["ZSCAN", key, cursor]).to_array()
}
