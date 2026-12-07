// ============ 脚本与函数命令 ============

///|
/// 执行 Lua 脚本
pub async fn Client::eval(
  self : Client,
  script : String,
  keys : Array[String],
  args : Array[String],
) -> RedisValue {
  let cmd = ["EVAL", script, keys.length().to_string(), ..keys, ..args]
  self.send(cmd)
}

///|
/// 执行只读 Lua 脚本
pub async fn Client::eval_ro(
  self : Client,
  script : String,
  keys : Array[String],
  args : Array[String],
) -> RedisValue {
  let cmd = ["EVAL_RO", script, keys.length().to_string(), ..keys, ..args]
  self.send(cmd)
}

///|
/// 根据给定的 SHA1 校验和执行缓存在服务器中的脚本
pub async fn Client::evalsha(
  self : Client,
  sha1 : String,
  keys : Array[String],
  args : Array[String],
) -> RedisValue {
  let cmd = ["EVALSHA", sha1, keys.length().to_string(), ..keys, ..args]
  self.send(cmd)
}

///|
/// 根据给定的 SHA1 校验和执行只读脚本
pub async fn Client::evalsha_ro(
  self : Client,
  sha1 : String,
  keys : Array[String],
  args : Array[String],
) -> RedisValue {
  let cmd = ["EVALSHA_RO", sha1, keys.length().to_string(), ..keys, ..args]
  self.send(cmd)
}

///|
/// 设置 Lua 脚本的调试模式
pub async fn Client::script_debug(self : Client, mode : String) -> RedisString {
  self.send(["SCRIPT", "DEBUG", mode]).to_string()
}

///|
/// 检查指定的脚本是否已经被保存在缓存中
pub async fn Client::script_exists(
  self : Client,
  sha1s : Array[String],
) -> RedisArray {
  let args = ["SCRIPT", "EXISTS", ..sha1s]
  self.send(args).to_array()
}

///|
/// 从脚本缓存中移除所有脚本
pub async fn Client::script_flush(self : Client, mode? : String) -> RedisString {
  let args = match mode {
    Some(m) => ["SCRIPT", "FLUSH", m]
    None => ["SCRIPT", "FLUSH"]
  }
  self.send(args).to_string()
}

///|
/// 杀死当前正在运行的 Lua 脚本
pub async fn Client::script_kill(self : Client) -> RedisString {
  self.send(["SCRIPT", "KILL"]).to_string()
}

///|
/// 将脚本添加到脚本缓存中，但并不立即执行
pub async fn Client::script_load(self : Client, script : String) -> RedisString {
  self.send(["SCRIPT", "LOAD", script]).to_string()
}

///|
/// 调用已加载的函数
pub async fn Client::fcall(
  self : Client,
  function_name : String,
  keys : Array[String],
  args : Array[String],
) -> RedisValue {
  let cmd = ["FCALL", function_name, keys.length().to_string(), ..keys, ..args]
  self.send(cmd)
}

///|
/// 调用只读函数
pub async fn Client::fcall_ro(
  self : Client,
  function_name : String,
  keys : Array[String],
  args : Array[String],
) -> RedisValue {
  let cmd = [
    "FCALL_RO",
    function_name,
    keys.length().to_string(),
    ..keys,
    ..args,
  ]
  self.send(cmd)
}

///|
/// 删除函数库
pub async fn Client::function_delete(
  self : Client,
  library_name : String,
) -> RedisString {
  self.send(["FUNCTION", "DELETE", library_name]).to_string()
}

///|
/// 导出所有已加载的函数库
pub async fn Client::function_dump(self : Client) -> RedisBulkString {
  self.send(["FUNCTION", "DUMP"]).to_bulk_string()
}

///|
/// 删除所有函数库
pub async fn Client::function_flush(
  self : Client,
  mode? : String,
) -> RedisString {
  let args = match mode {
    Some(m) => ["FUNCTION", "FLUSH", m]
    None => ["FUNCTION", "FLUSH"]
  }
  self.send(args).to_string()
}

///|
/// 杀死当前正在运行的函数
pub async fn Client::function_kill(self : Client) -> RedisString {
  self.send(["FUNCTION", "KILL"]).to_string()
}

///|
/// 列出所有已加载的函数库
pub async fn Client::function_list(
  self : Client,
  libraryname? : String,
  withcode~ : Bool = false,
) -> RedisValue {
  let args = ["FUNCTION", "LIST"]
  if libraryname is Some(name) {
    args.push("LIBRARYNAME")
    args.push(name)
  }
  if withcode {
    args.push("WITHCODE")
  }
  self.send(args)
}

///|
/// 加载函数库
pub async fn Client::function_load(
  self : Client,
  function_code : String,
  replace~ : Bool = false,
) -> RedisString {
  let args = ["FUNCTION", "LOAD"]
  if replace {
    args.push("REPLACE")
  }
  args.push(function_code)
  self.send(args).to_string()
}

///|
/// 从序列化数据恢复函数库
pub async fn Client::function_restore(
  self : Client,
  serialized_value : String,
  policy? : String,
) -> RedisString {
  let args = ["FUNCTION", "RESTORE", serialized_value]
  if policy is Some(p) {
    args.push(p)
  }
  self.send(args).to_string()
}

///|
/// 返回当前正在运行的函数和引擎的统计信息
pub async fn Client::function_stats(self : Client) -> RedisValue {
  self.send(["FUNCTION", "STATS"])
}
