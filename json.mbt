// ============ JSON 命令 ============

///|
/// JSON.SET - 设置JSON值
pub async fn Client::json_set(
  self : Client,
  key : String,
  path : String,
  value : String,
) -> RedisJson {
  self.send(["JSON.SET", key, path, value]).to_json()
}

///|
/// JSON.GET - 获取JSON值
pub async fn Client::json_get(
  self : Client,
  key : String,
  path : String,
) -> RedisJson {
  self.send(["JSON.GET", key, path]).to_json()
}

///|
/// JSON.DEL - 删除JSON路径
pub async fn Client::json_del(
  self : Client,
  key : String,
  path : String,
) -> RedisInt {
  self.send(["JSON.DEL", key, path]).to_int()
}

///|
/// JSON.TYPE - 获取JSON值类型
pub async fn Client::json_type(
  self : Client,
  key : String,
  path : String,
) -> RedisString {
  self.send(["JSON.TYPE", key, path]).to_string()
}

///|
/// JSON.STRLEN - 获取JSON字符串长度
pub async fn Client::json_strlen(
  self : Client,
  key : String,
  path : String,
) -> RedisInt {
  self.send(["JSON.STRLEN", key, path]).to_int()
}

///|
/// JSON.ARRLEN - 获取JSON数组长度
pub async fn Client::json_arrlen(
  self : Client,
  key : String,
  path : String,
) -> RedisInt {
  self.send(["JSON.ARRLEN", key, path]).to_int()
}

///|
/// JSON.ARRAPPEND - 向JSON数组追加元素
pub async fn Client::json_arrappend(
  self : Client,
  key : String,
  path : String,
  values : Array[String],
) -> RedisInt {
  let args = ["JSON.ARRAPPEND", key, path, ..values]
  self.send(args).to_int()
}

///|
/// JSON.ARRINSERT - 在JSON数组指定位置插入元素
pub async fn Client::json_arrinsert(
  self : Client,
  key : String,
  path : String,
  index : Int32,
  values : Array[String],
) -> RedisInt {
  let args = ["JSON.ARRINSERT", key, path, index.to_string(), ..values]
  self.send(args).to_int()
}

///|
/// JSON.ARRPOP - 从JSON数组弹出元素
pub async fn Client::json_arrpop(
  self : Client,
  key : String,
  path : String,
  index : Int32,
) -> RedisString {
  self.send(["JSON.ARRPOP", key, path, index.to_string()]).to_string()
}

///|
/// JSON.ARRTRIM - 修剪JSON数组
pub async fn Client::json_arrtrim(
  self : Client,
  key : String,
  path : String,
  start : Int32,
  stop : Int32,
) -> RedisInt {
  self
  .send(["JSON.ARRTRIM", key, path, start.to_string(), stop.to_string()])
  .to_int()
}

///|
/// JSON.OBJKEYS - 获取JSON对象的键
pub async fn Client::json_objkeys(
  self : Client,
  key : String,
  path : String,
) -> RedisArray {
  self.send(["JSON.OBJKEYS", key, path]).to_array()
}

///|
/// JSON.OBJLEN - 获取JSON对象的键数量
pub async fn Client::json_objlen(
  self : Client,
  key : String,
  path : String,
) -> RedisInt {
  self.send(["JSON.OBJLEN", key, path]).to_int()
}

///|
/// JSON.NUMINCRBY - 对JSON数值进行增量操作
pub async fn Client::json_numincrby(
  self : Client,
  key : String,
  path : String,
  value : String,
) -> RedisString {
  self.send(["JSON.NUMINCRBY", key, path, value]).to_string()
}

///|
/// JSON.NUMMULTBY - 对JSON数值进行乘法操作
pub async fn Client::json_nummultby(
  self : Client,
  key : String,
  path : String,
  value : String,
) -> RedisString {
  self.send(["JSON.NUMMULTBY", key, path, value]).to_string()
}

///|
/// JSON.STRAPPEND - 向JSON字符串追加内容
pub async fn Client::json_strappend(
  self : Client,
  key : String,
  path : String,
  value : String,
) -> RedisInt {
  self.send(["JSON.STRAPPEND", key, path, value]).to_int()
}

///|
/// JSON.TOGGLE - 切换JSON布尔值
pub async fn Client::json_toggle(
  self : Client,
  key : String,
  path : String,
) -> RedisInt {
  self.send(["JSON.TOGGLE", key, path]).to_int()
}

///|
/// JSON.CLEAR - 清空JSON值
pub async fn Client::json_clear(
  self : Client,
  key : String,
  path : String,
) -> RedisInt {
  self.send(["JSON.CLEAR", key, path]).to_int()
}

///|
/// JSON.FORGET - 删除JSON路径（JSON.DEL的别名）
pub async fn Client::json_forget(
  self : Client,
  key : String,
  path : String,
) -> RedisInt {
  self.send(["JSON.FORGET", key, path]).to_int()
}

///|
/// JSON.RESP - 以RESP格式返回JSON值
pub async fn Client::json_resp(
  self : Client,
  key : String,
  path : String,
) -> RedisArray {
  self.send(["JSON.RESP", key, path]).to_array()
}

///|
/// JSON.DEBUG - JSON调试命令
pub async fn Client::json_debug(
  self : Client,
  subcommand : String,
  key : String,
  path : String,
) -> RedisString {
  self.send(["JSON.DEBUG", subcommand, key, path]).to_string()
}

///|
/// JSON.DEBUG MEMORY - 获取JSON值的内存占用
pub async fn Client::json_debug_memory(
  self : Client,
  key : String,
  path? : String,
) -> RedisInt {
  let args = match path {
    Some(p) => ["JSON.DEBUG", "MEMORY", key, p]
    None => ["JSON.DEBUG", "MEMORY", key]
  }
  self.send(args).to_int()
}

///|
/// JSON.ARRINDEX - 查找元素在JSON数组中的索引
pub async fn Client::json_arrindex(
  self : Client,
  key : String,
  path : String,
  value : String,
  start? : Int32,
  stop? : Int32,
) -> RedisInt {
  let args = ["JSON.ARRINDEX", key, path, value]
  if start is Some(s) {
    args.push(s.to_string())
    if stop is Some(e) {
      args.push(e.to_string())
    }
  }
  self.send(args).to_int()
}

///|
/// JSON.MERGE - 合并JSON值到指定路径
pub async fn Client::json_merge(
  self : Client,
  key : String,
  path : String,
  value : String,
) -> RedisString {
  self.send(["JSON.MERGE", key, path, value]).to_string()
}

///|
/// JSON.MGET - 批量获取多个键的JSON值
pub async fn Client::json_mget(
  self : Client,
  keys : Array[String],
  path : String,
) -> RedisArray {
  let args = ["JSON.MGET", ..keys, path]
  self.send(args).to_array()
}

///|
/// JSON.MSET - 批量设置多个键的JSON值
pub async fn Client::json_mset(
  self : Client,
  triplets : Array[(String, String, String)],
) -> RedisString {
  let args = ["JSON.MSET"]
  for triplet in triplets {
    let (key, path, value) = triplet
    args.push(key)
    args.push(path)
    args.push(value)
  }
  self.send(args).to_string()
}
