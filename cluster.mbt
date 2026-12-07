// ============ 集群命令 ============

///|
pub async fn Client::cluster_addslots(
  self : Client,
  slots : Array[Int32],
) -> RedisString {
  let slot_strings = slots.map(fn(slot) { slot.to_string() })
  let args = ["CLUSTER", "ADDSLOTS", ..slot_strings]
  self.send(args).to_string()
}

///|
pub async fn Client::cluster_addslotsrange(
  self : Client,
  ranges : Array[(Int32, Int32)],
) -> RedisString {
  let range_strings = []
  for range in ranges {
    let (start, end) = range
    range_strings.push(start.to_string())
    range_strings.push(end.to_string())
  }
  let args = ["CLUSTER", "ADDSLOTSRANGE", ..range_strings]
  self.send(args).to_string()
}

///|
pub async fn Client::cluster_bumpepoch(self : Client) -> RedisString {
  self.send(["CLUSTER", "BUMPEPOCH"]).to_string()
}

///|
pub async fn Client::cluster_count_failure_reports(
  self : Client,
  node_id : String,
) -> RedisInt {
  self.send(["CLUSTER", "COUNT-FAILURE-REPORTS", node_id]).to_int()
}

///|
pub async fn Client::cluster_countkeysinslot(
  self : Client,
  slot : Int32,
) -> RedisInt {
  self.send(["CLUSTER", "COUNTKEYSINSLOT", slot.to_string()]).to_int()
}

///|
pub async fn Client::cluster_delslots(
  self : Client,
  slots : Array[Int32],
) -> RedisString {
  let slot_strings = slots.map(fn(slot) { slot.to_string() })
  let args = ["CLUSTER", "DELSLOTS", ..slot_strings]
  self.send(args).to_string()
}

///|
pub async fn Client::cluster_delslotsrange(
  self : Client,
  ranges : Array[(Int32, Int32)],
) -> RedisString {
  let range_strings = []
  for range in ranges {
    let (start, end) = range
    range_strings.push(start.to_string())
    range_strings.push(end.to_string())
  }
  let args = ["CLUSTER", "DELSLOTSRANGE", ..range_strings]
  self.send(args).to_string()
}

///|
pub async fn Client::cluster_failover(
  self : Client,
  option? : String,
) -> RedisString {
  let args = match option {
    Some(opt) => ["CLUSTER", "FAILOVER", opt]
    None => ["CLUSTER", "FAILOVER"]
  }
  self.send(args).to_string()
}

///|
pub async fn Client::cluster_flushslots(self : Client) -> RedisString {
  self.send(["CLUSTER", "FLUSHSLOTS"]).to_string()
}

///|
pub async fn Client::cluster_forget(
  self : Client,
  node_id : String,
) -> RedisString {
  self.send(["CLUSTER", "FORGET", node_id]).to_string()
}

///|
pub async fn Client::cluster_getkeysinslot(
  self : Client,
  slot : Int32,
  count : Int32,
) -> RedisArray {
  self
  .send(["CLUSTER", "GETKEYSINSLOT", slot.to_string(), count.to_string()])
  .to_array()
}

///|
pub async fn Client::cluster_info(self : Client) -> RedisString {
  self.send(["CLUSTER", "INFO"]).to_string()
}

///|
pub async fn Client::cluster_keyslot(self : Client, key : String) -> RedisInt {
  self.send(["CLUSTER", "KEYSLOT", key]).to_int()
}

///|
pub async fn Client::cluster_links(self : Client) -> RedisArray {
  self.send(["CLUSTER", "LINKS"]).to_array()
}

///|
pub async fn Client::cluster_meet(
  self : Client,
  ip : String,
  port : Int32,
  cluster_bus_port? : Int32,
) -> RedisString {
  let args = match cluster_bus_port {
    Some(bus_port) =>
      ["CLUSTER", "MEET", ip, port.to_string(), bus_port.to_string()]
    None => ["CLUSTER", "MEET", ip, port.to_string()]
  }
  self.send(args).to_string()
}

///|
pub async fn Client::cluster_myid(self : Client) -> RedisString {
  self.send(["CLUSTER", "MYID"]).to_string()
}

///|
pub async fn Client::cluster_myshardid(self : Client) -> RedisString {
  self.send(["CLUSTER", "MYSHARDID"]).to_string()
}

///|
pub async fn Client::cluster_nodes(self : Client) -> RedisString {
  self.send(["CLUSTER", "NODES"]).to_string()
}

///|
pub async fn Client::cluster_replicas(
  self : Client,
  node_id : String,
) -> RedisArray {
  self.send(["CLUSTER", "REPLICAS", node_id]).to_array()
}

///|
pub async fn Client::cluster_replicate(
  self : Client,
  node_id : String,
) -> RedisString {
  self.send(["CLUSTER", "REPLICATE", node_id]).to_string()
}

///|
pub async fn Client::cluster_reset(
  self : Client,
  reset_type? : String,
) -> RedisString {
  let args = match reset_type {
    Some(type_) => ["CLUSTER", "RESET", type_]
    None => ["CLUSTER", "RESET"]
  }
  self.send(args).to_string()
}

///|
pub async fn Client::cluster_saveconfig(self : Client) -> RedisString {
  self.send(["CLUSTER", "SAVECONFIG"]).to_string()
}

///|
pub async fn Client::cluster_set_config_epoch(
  self : Client,
  config_epoch : Int32,
) -> RedisString {
  self
  .send(["CLUSTER", "SET-CONFIG-EPOCH", config_epoch.to_string()])
  .to_string()
}

///|
pub async fn Client::cluster_setslot(
  self : Client,
  slot : Int32,
  subcommand : String,
  node_id? : String,
) -> RedisString {
  let args = match node_id {
    Some(id) => ["CLUSTER", "SETSLOT", slot.to_string(), subcommand, id]
    None => ["CLUSTER", "SETSLOT", slot.to_string(), subcommand]
  }
  self.send(args).to_string()
}

///|
pub async fn Client::cluster_shards(self : Client) -> RedisArray {
  self.send(["CLUSTER", "SHARDS"]).to_array()
}

///|
pub async fn Client::cluster_slaves(
  self : Client,
  node_id : String,
) -> RedisArray {
  self.send(["CLUSTER", "SLAVES", node_id]).to_array()
}

///|
pub async fn Client::cluster_slot_stats(
  self : Client,
  slots : Array[Int32],
) -> RedisArray {
  let slot_strings = slots.map(fn(slot) { slot.to_string() })
  let args = ["CLUSTER", "SLOTS", "STATS", ..slot_strings]
  self.send(args).to_array()
}

///|
pub async fn Client::cluster_slots(self : Client) -> RedisArray {
  self.send(["CLUSTER", "SLOTS"]).to_array()
}

///|
pub async fn Client::asking(self : Client) -> RedisString {
  self.send(["ASKING"]).to_string()
}

///|
pub async fn Client::readonly_(self : Client) -> RedisString {
  self.send(["READONLY"]).to_string()
}

///|
pub async fn Client::readwrite(self : Client) -> RedisString {
  self.send(["READWRITE"]).to_string()
}
