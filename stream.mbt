// ============ 流命令 ============

///|
/// 添加条目到流
pub async fn Client::xadd(
  self : Client,
  key : String,
  id : String,
  field_values : Map[String, String],
) -> RedisString {
  let values : Array[String] = []
  for k, v in field_values.iter2() {
    values.push(k)
    values.push(v)
  }
  let args = ["XADD", key, id, ..values]
  self.send(args).to_string()
}

///|
/// 读取流条目
pub async fn Client::xread(
  self : Client,
  count? : Int32,
  block? : Int32,
  streams : Array[(String, String)],
) -> RedisStreamResult {
  let args = ["XREAD"]
  if count is Some(c) {
    args.append(["COUNT", c.to_string()])
  }
  if block is Some(b) {
    args.append(["BLOCK", b.to_string()])
  }
  let (keys, ids) = streams.unzip()
  args.append(["STREAMS", ..keys, ..ids])
  self.send(args).to_stream()
}

///|
/// 范围查询流条目
pub async fn Client::xrange(
  self : Client,
  key : String,
  start~ : String,
  end~ : String,
  count? : Int32,
) -> RedisStreamMessageArray {
  let args = ["XRANGE", key, start, end]
  if count is Some(c) {
    args.append(["COUNT", c.to_string()])
  }
  self.send(args).to_stream_message_array()
}

///|
/// 反向范围查询流条目
pub async fn Client::xrevrange(
  self : Client,
  key : String,
  end~ : String,
  start~ : String,
  count? : Int32,
) -> RedisStreamMessageArray {
  let args = ["XREVRANGE", key, end, start]
  if count is Some(c) {
    args.append(["COUNT", c.to_string()])
  }
  self.send(args).to_stream_message_array()
}

///|
/// 获取流长度
pub async fn Client::xlen(self : Client, key : String) -> RedisInt {
  self.send(["XLEN", key]).to_int()
}

///|
/// 删除流条目
pub async fn Client::xdel(
  self : Client,
  key : String,
  ids : Array[String],
) -> RedisInt {
  let args = ["XDEL", key, ..ids]
  self.send(args).to_int()
}

///|
pub(all) enum XTrimStrategy {
  MaxLen
  MinID
}

///|
impl Show for XTrimStrategy with fn output(self, logger) {
  logger.write_string(Show::to_string(self))
}

///|
impl Show for XTrimStrategy with fn to_string(self) {
  match self {
    MaxLen => "MAXLEN"
    MinID => "MINID"
  }
}

///|
/// 修剪流
pub async fn Client::xtrim(
  self : Client,
  key : String,
  strategy~ : XTrimStrategy,
  threshold~ : Int64,
  approximate~ : Bool = false,
  limit? : Int32,
  keepref~ : Bool = false,
  delref~ : Bool = false,
  acked~ : Bool = false,
) -> RedisInt {
  let args = ["XTRIM", key, Show::to_string(strategy)]
  if approximate {
    args.push("~")
  }
  args.push(threshold.to_string())
  if limit is Some(l) {
    args.append(["LIMIT", l.to_string()])
  }
  if keepref {
    args.push("KEEPREF")
  }
  if delref {
    args.push("DELREF")
  }
  if acked {
    args.push("ACKED")
  }
  self.send(args).to_int()
}

///|
/// 创建消费者组
pub async fn Client::xgroup_create(
  self : Client,
  key : String,
  group : String,
  id : String,
  mkstream : Bool,
) -> RedisString {
  let args = ["XGROUP", "CREATE", key, group, id]
  if mkstream {
    args.push("MKSTREAM")
  }
  self.send(args).to_string()
}

///|
/// 销毁消费者组
pub async fn Client::xgroup_destroy(
  self : Client,
  key : String,
  group : String,
) -> RedisInt {
  self.send(["XGROUP", "DESTROY", key, group]).to_int()
}

///|
/// 创建消费者
pub async fn Client::xgroup_createconsumer(
  self : Client,
  key : String,
  group : String,
  consumer : String,
) -> RedisInt {
  self.send(["XGROUP", "CREATECONSUMER", key, group, consumer]).to_int()
}

///|
/// 删除消费者
pub async fn Client::xgroup_delconsumer(
  self : Client,
  key : String,
  group : String,
  consumer : String,
) -> RedisInt {
  self.send(["XGROUP", "DELCONSUMER", key, group, consumer]).to_int()
}

///|
/// 设置消费者组ID
pub async fn Client::xgroup_setid(
  self : Client,
  key : String,
  group : String,
  id : String,
) -> RedisString {
  self.send(["XGROUP", "SETID", key, group, id]).to_string()
}

///|
/// 消费者组读取
pub async fn Client::xreadgroup(
  self : Client,
  group : String,
  consumer : String,
  count? : Int32,
  block? : Int32,
  noack~ : Bool = false,
  streams : Array[(String, String)],
) -> RedisResult[RedisStream] {
  let args = ["XREADGROUP", "GROUP", group, consumer]
  if count is Some(c) {
    args.append(["COUNT", c.to_string()])
  }
  if block is Some(b) {
    args.append(["BLOCK", b.to_string()])
  }
  if noack {
    args.push("NOACK")
  }
  let (keys, ids) = streams.unzip()
  args.append(["STREAMS", ..keys, ..ids])
  self.send(args).to_stream()
}

///|
/// 确认消息
pub async fn Client::xack(
  self : Client,
  key : String,
  group : String,
  ids : Array[String],
) -> RedisInt {
  let args = ["XACK", key, group, ..ids]
  self.send(args).to_int()
}

///|
/// 查看待处理消息
pub async fn Client::xpending(
  self : Client,
  key : String,
  group : String,
) -> RedisArray {
  self.send(["XPENDING", key, group]).to_array()
}

///|
/// 查看待处理消息详情
pub async fn Client::xpending_range(
  self : Client,
  key : String,
  group : String,
  start~ : String,
  end~ : String,
  count~ : Int32,
  consumer? : String,
) -> RedisArray {
  let args = ["XPENDING", key, group, start, end, count.to_string()]
  if consumer is Some(c) {
    args.push(c)
  }
  self.send(args).to_array()
}

///|
/// 声明消息
pub async fn Client::xclaim(
  self : Client,
  key : String,
  group : String,
  consumer : String,
  min_idle_time : Int32,
  ids : Array[String],
) -> RedisArray {
  let args = ["XCLAIM", key, group, consumer, min_idle_time.to_string(), ..ids]
  self.send(args).to_array()
}

///|
/// 自动声明消息
pub async fn Client::xautoclaim(
  self : Client,
  key : String,
  group : String,
  consumer : String,
  min_idle_time : Int32,
  start~ : String,
  count? : Int32,
) -> RedisArray {
  let args = [
    "XAUTOCLAIM",
    key,
    group,
    consumer,
    min_idle_time.to_string(),
    start,
  ]
  if count is Some(c) {
    args.append(["COUNT", c.to_string()])
  }
  self.send(args).to_array()
}

///|
/// 获取流信息
pub async fn Client::xinfo_stream(self : Client, key : String) -> RedisArray {
  self.send(["XINFO", "STREAM", key]).to_array()
}

///|
/// 获取消费者组信息
pub async fn Client::xinfo_groups(self : Client, key : String) -> RedisArray {
  self.send(["XINFO", "GROUPS", key]).to_array()
}

///|
/// 获取消费者信息
pub async fn Client::xinfo_consumers(
  self : Client,
  key : String,
  group : String,
) -> RedisArray {
  self.send(["XINFO", "CONSUMERS", key, group]).to_array()
}

///|
/// 设置流的最后生成ID
pub async fn Client::xsetid(
  self : Client,
  key : String,
  last_id : String,
  entries_added? : Int64,
  max_deleted_id? : String,
) -> RedisString {
  let args = ["XSETID", key, last_id]
  if entries_added is Some(n) {
    args.append(["ENTRIESADDED", n.to_string()])
  }
  if max_deleted_id is Some(id) {
    args.append(["MAXDELETEDID", id])
  }
  self.send(args).to_string()
}

///|
/// 确认并删除流条目
pub async fn Client::xackdel(
  self : Client,
  key : String,
  group : String,
  ids : Array[String],
  mode? : String,
) -> RedisArray {
  let args = ["XACKDEL", key, group]
  if mode is Some(m) {
    args.push(m)
  }
  args.push("IDS")
  args.push(ids.length().to_string())
  args.append(ids)
  self.send(args).to_array()
}

///|
/// 带引用模式删除流条目
pub async fn Client::xdelex(
  self : Client,
  key : String,
  ids : Array[String],
  mode? : String,
) -> RedisArray {
  let args = ["XDELEX", key]
  if mode is Some(m) {
    args.push(m)
  }
  args.push("IDS")
  args.push(ids.length().to_string())
  args.append(ids)
  self.send(args).to_array()
}
