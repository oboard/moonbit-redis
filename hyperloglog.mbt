// ============ HyperLogLog 命令 ============

///|
/// 将任意数量的元素添加到指定的 HyperLogLog 里面
pub async fn Client::pfadd(
  self : Client,
  key : String,
  elements : Array[String],
) -> RedisInt {
  let args = ["PFADD", key, ..elements]
  self.send(args).to_int()
}

///|
/// 返回给定 HyperLogLog 的基数估算值
pub async fn Client::pfcount(self : Client, keys : Array[String]) -> RedisInt {
  let args = ["PFCOUNT", ..keys]
  self.send(args).to_int()
}

///|
/// 将多个 HyperLogLog 合并为一个 HyperLogLog
pub async fn Client::pfmerge(
  self : Client,
  destkey : String,
  sourcekeys : Array[String],
) -> RedisString {
  let args = ["PFMERGE", destkey, ..sourcekeys]
  self.send(args).to_string()
}

///|
/// HyperLogLog 内部调试命令
pub async fn Client::pfdebug(
  self : Client,
  subcommand : String,
  key : String,
) -> RedisValue {
  self.send(["PFDEBUG", subcommand, key])
}

///|
/// HyperLogLog 内部自检命令
pub async fn Client::pfselftest(self : Client) -> RedisString {
  self.send(["PFSELFTEST"]).to_string()
}
