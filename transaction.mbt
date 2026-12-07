// ============ 事务命令 ============

///|
/// 标记一个事务块的开始
pub async fn Client::multi(self : Client) -> RedisString {
  self.send(["MULTI"]).to_string()
}

///|
/// 执行所有事务块内的命令
pub async fn Client::exec(self : Client) -> RedisValue {
  self.send(["EXEC"])
}

///|
/// 取消事务，放弃执行事务块内的所有命令
pub async fn Client::discard(self : Client) -> RedisString {
  self.send(["DISCARD"]).to_string()
}

///|
/// 监视一个或多个键，如果在事务执行之前这些键被改动，则事务被打断
pub async fn Client::watch(self : Client, keys : Array[String]) -> RedisString {
  let args = ["WATCH", ..keys]
  self.send(args).to_string()
}

///|
/// 取消 WATCH 命令对所有键的监视
pub async fn Client::unwatch(self : Client) -> RedisString {
  self.send(["UNWATCH"]).to_string()
}
