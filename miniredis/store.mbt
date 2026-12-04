///|
pub(all) enum MiniData {
  MiniString(String)
  MiniList(Array[String])
  MiniHash(@hashmap.HashMap[String, String])
  MiniSet(@hashset.HashSet[String])
  MiniZSet(@hashmap.HashMap[String, Double])
  MiniStream(Array[(String, Array[String])])
}

///|
pub struct MiniStore {
  priv dbs : Array[@hashmap.HashMap[String, MiniData]]
  priv expires : Array[@hashmap.HashMap[String, Int64]]
}

///|
pub fn MiniStore::MiniStore() -> MiniStore {
  let dbs : Array[@hashmap.HashMap[String, MiniData]] = []
  let expires : Array[@hashmap.HashMap[String, Int64]] = []
  for _ in 0..<16 {
    dbs.push(@hashmap.HashMap([]))
    expires.push(@hashmap.HashMap([]))
  }
  { dbs, expires, }
}

///|
pub fn MiniStore::db_count(self : MiniStore) -> Int32 {
  ignore(self)
  16
}

///|
fn MiniStore::valid_db(self : MiniStore, db : Int32) -> Bool {
  db >= 0 && db < self.dbs.length()
}

///|
fn MiniStore::expire_if_needed(
  self : MiniStore,
  db : Int32,
  key : String,
) -> Unit {
  match self.expires[db.to_int()].get(key) {
    Some(deadline) =>
      if @async.now() >= deadline {
        self.dbs[db.to_int()].remove(key)
        self.expires[db.to_int()].remove(key)
      }
    None => ()
  }
}

///|
pub fn MiniStore::get(self : MiniStore, db : Int32, key : String) -> String? {
  if !self.valid_db(db) {
    return None
  }
  self.expire_if_needed(db, key)
  match self.dbs[db.to_int()].get(key) {
    Some(MiniString(value)) => Some(value)
    _ => None
  }
}

///|
pub fn MiniStore::set(
  self : MiniStore,
  db : Int32,
  key : String,
  value : String,
) -> Unit {
  if self.valid_db(db) {
    self.dbs[db.to_int()].set(key, MiniString(value))
    self.expires[db.to_int()].remove(key)
  }
}

///|
pub fn MiniStore::del(
  self : MiniStore,
  db : Int32,
  keys : Array[String],
) -> Int32 {
  if !self.valid_db(db) {
    return 0
  }
  let mut removed = 0
  for key in keys {
    self.expire_if_needed(db, key)
    if self.dbs[db.to_int()].get(key) is Some(_) {
      self.dbs[db.to_int()].remove(key)
      self.expires[db.to_int()].remove(key)
      removed += 1
    }
  }
  removed
}

///|
pub fn MiniStore::exists(
  self : MiniStore,
  db : Int32,
  keys : Array[String],
) -> Int32 {
  if !self.valid_db(db) {
    return 0
  }
  let mut found = 0
  for key in keys {
    self.expire_if_needed(db, key)
    if self.dbs[db.to_int()].get(key) is Some(_) {
      found += 1
    }
  }
  found
}

///|
pub fn MiniStore::keys(self : MiniStore, db : Int32) -> Array[String] {
  if !self.valid_db(db) {
    return []
  }
  let result : Array[String] = []
  for key in self.dbs[db.to_int()].keys() {
    self.expire_if_needed(db, key)
  }
  for key in self.dbs[db.to_int()].keys() {
    result.push(key)
  }
  result
}

///|
pub fn MiniStore::flushdb(self : MiniStore, db : Int32) -> Unit {
  if self.valid_db(db) {
    self.dbs[db.to_int()].clear()
    self.expires[db.to_int()].clear()
  }
}

///|
pub fn MiniStore::flushall(self : MiniStore) -> Unit {
  for db in 0..<self.dbs.length() {
    self.dbs[db].clear()
    self.expires[db].clear()
  }
}

///|
pub fn MiniStore::expire(
  self : MiniStore,
  db : Int32,
  key : String,
  milliseconds : Int64,
) -> Int32 {
  if !self.valid_db(db) {
    return 0
  }
  self.expire_if_needed(db, key)
  if self.dbs[db.to_int()].get(key) is None {
    return 0
  }
  self.expires[db.to_int()].set(key, @async.now() + milliseconds)
  1
}

///|
pub fn MiniStore::persist(self : MiniStore, db : Int32, key : String) -> Int32 {
  if !self.valid_db(db) {
    return 0
  }
  self.expire_if_needed(db, key)
  if self.dbs[db.to_int()].get(key) is None {
    return 0
  }
  if self.expires[db.to_int()].get(key) is Some(_) {
    self.expires[db.to_int()].remove(key)
    return 1
  }
  0
}

///|
pub fn MiniStore::ttl(self : MiniStore, db : Int32, key : String) -> Int64 {
  if !self.valid_db(db) {
    return -2
  }
  self.expire_if_needed(db, key)
  if self.dbs[db.to_int()].get(key) is None {
    return -2
  }
  match self.expires[db.to_int()].get(key) {
    None => -1
    Some(deadline) => (deadline - @async.now()).max(0) / 1000
  }
}

///|
pub fn MiniStore::pttl(self : MiniStore, db : Int32, key : String) -> Int64 {
  if !self.valid_db(db) {
    return -2
  }
  self.expire_if_needed(db, key)
  if self.dbs[db.to_int()].get(key) is None {
    return -2
  }
  match self.expires[db.to_int()].get(key) {
    None => -1
    Some(deadline) => (deadline - @async.now()).max(0)
  }
}

///|
pub fn MiniStore::expiretime(
  self : MiniStore,
  db : Int32,
  key : String,
  milliseconds : Bool,
) -> Int64 {
  if !self.valid_db(db) {
    return -2
  }
  self.expire_if_needed(db, key)
  if self.dbs[db.to_int()].get(key) is None {
    return -2
  }
  match self.expires[db.to_int()].get(key) {
    None => -1
    Some(deadline) =>
      if milliseconds {
        deadline / 1000
      } else {
        deadline / 1000
      }
  }
}

///|
pub fn MiniStore::data(self : MiniStore, db : Int32, key : String) -> MiniData? {
  if !self.valid_db(db) {
    return None
  }
  self.expire_if_needed(db, key)
  self.dbs[db.to_int()].get(key)
}

///|
pub fn MiniStore::set_data(
  self : MiniStore,
  db : Int32,
  key : String,
  data : MiniData,
) -> Unit {
  if self.valid_db(db) {
    self.dbs[db.to_int()].set(key, data)
  }
}
