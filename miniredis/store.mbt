///|
pub(all) enum MiniData {
  MiniString(String)
  MiniList(Array[String])
  MiniHash(@hashmap.HashMap[String, String])
  MiniSet(@hashset.HashSet[String])
  MiniZSet(@hashmap.HashMap[String, Double])
  MiniStream(Array[(String, Array[String])])
  MiniHll(@hashset.HashSet[String])
  MiniGeo(@hashmap.HashMap[String, (Double, Double)])
  MiniJson(Json)
}

///|
pub struct MiniStore {
  priv dbs : Array[@hashmap.HashMap[String, MiniData]]
  priv expires : Array[@hashmap.HashMap[String, Int64]]
  priv hash_expires : Array[
    @hashmap.HashMap[String, @hashmap.HashMap[String, Int64]],
  ]
  priv scripts : @hashmap.HashMap[String, String]
  priv configs : @hashmap.HashMap[String, String]
  priv acl_users : @hashmap.HashMap[String, Array[String]]
}

///|
pub fn MiniStore::MiniStore() -> MiniStore {
  let dbs : Array[@hashmap.HashMap[String, MiniData]] = []
  let expires : Array[@hashmap.HashMap[String, Int64]] = []
  let hash_expires : Array[
    @hashmap.HashMap[String, @hashmap.HashMap[String, Int64]],
  ] = []
  for _ in 0..<16 {
    dbs.push(@hashmap.HashMap([]))
    expires.push(@hashmap.HashMap([]))
    hash_expires.push(@hashmap.HashMap([]))
  }
  let configs : @hashmap.HashMap[String, String] = @hashmap.HashMap([
    ("databases", "16"),
    ("maxmemory", "0"),
    ("save", ""),
    ("appendonly", "no"),
  ])
  let acl_users : @hashmap.HashMap[String, Array[String]] = @hashmap.HashMap([
    ("default", ["on", "nopass", "~*", "&*", "+@all"]),
  ])
  {
    dbs,
    expires,
    hash_expires,
    scripts: @hashmap.HashMap([]),
    configs,
    acl_users,
  }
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
        self.hash_expires[db.to_int()].remove(key)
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
    self.hash_expires[db.to_int()].remove(key)
  }
}

///|
pub fn MiniStore::set_keep_ttl(
  self : MiniStore,
  db : Int32,
  key : String,
  value : String,
) -> Unit {
  if self.valid_db(db) {
    self.dbs[db.to_int()].set(key, MiniString(value))
    self.hash_expires[db.to_int()].remove(key)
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
      self.hash_expires[db.to_int()].remove(key)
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
  let snapshot : Array[String] = []
  for key in self.dbs[db.to_int()].keys() {
    snapshot.push(key)
  }
  for key in snapshot {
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
    self.hash_expires[db.to_int()].clear()
  }
}

///|
pub fn MiniStore::flushall(self : MiniStore) -> Unit {
  for db in 0..<self.dbs.length() {
    self.dbs[db].clear()
    self.expires[db].clear()
    self.hash_expires[db].clear()
  }
}

///|
pub fn MiniStore::swapdb(self : MiniStore, db1 : Int32, db2 : Int32) -> Bool {
  if !self.valid_db(db1) || !self.valid_db(db2) {
    return false
  }
  if db1 == db2 {
    return true
  }
  let i1 = db1.to_int()
  let i2 = db2.to_int()
  let tmp_db = self.dbs[i1]
  self.dbs[i1] = self.dbs[i2]
  self.dbs[i2] = tmp_db
  let tmp_exp = self.expires[i1]
  self.expires[i1] = self.expires[i2]
  self.expires[i2] = tmp_exp
  let tmp_hexp = self.hash_expires[i1]
  self.hash_expires[i1] = self.hash_expires[i2]
  self.hash_expires[i2] = tmp_hexp
  true
}

///|
pub fn MiniStore::expire(
  self : MiniStore,
  db : Int32,
  key : String,
  milliseconds : Int64,
) -> Int32 {
  self.expire_at(db, key, @async.now() + milliseconds)
}

///|
pub fn MiniStore::expire_at(
  self : MiniStore,
  db : Int32,
  key : String,
  deadline_ms : Int64,
) -> Int32 {
  if !self.valid_db(db) {
    return 0
  }
  self.expire_if_needed(db, key)
  if self.dbs[db.to_int()].get(key) is None {
    return 0
  }
  if deadline_ms <= @async.now() {
    self.dbs[db.to_int()].remove(key)
    self.expires[db.to_int()].remove(key)
    self.hash_expires[db.to_int()].remove(key)
    return 1
  }
  self.expires[db.to_int()].set(key, deadline_ms)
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
    Some(deadline) => if milliseconds { deadline } else { deadline / 1000 }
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

///|
pub fn MiniStore::prune_hash_fields(
  self : MiniStore,
  db : Int32,
  key : String,
) -> Unit {
  if !self.valid_db(db) {
    return
  }
  match self.hash_expires[db.to_int()].get(key) {
    None => ()
    Some(field_exps) => {
      let now = @async.now()
      let expired_fields : Array[String] = []
      for field, deadline in field_exps.iter2() {
        if now >= deadline {
          expired_fields.push(field)
        }
      }
      if !expired_fields.is_empty() {
        match self.dbs[db.to_int()].get(key) {
          Some(MiniHash(hash)) => {
            for field in expired_fields {
              hash.remove(field)
              field_exps.remove(field)
            }
            if hash.is_empty() {
              self.dbs[db.to_int()].remove(key)
              self.expires[db.to_int()].remove(key)
              self.hash_expires[db.to_int()].remove(key)
            }
          }
          _ => self.hash_expires[db.to_int()].remove(key)
        }
      }
    }
  }
}

///|
pub fn MiniStore::set_hash_field_expire(
  self : MiniStore,
  db : Int32,
  key : String,
  field : String,
  deadline_ms : Int64,
) -> Unit {
  if !self.valid_db(db) {
    return
  }
  let map = match self.hash_expires[db.to_int()].get(key) {
    Some(m) => m
    None => {
      let m : @hashmap.HashMap[String, Int64] = @hashmap.HashMap([])
      self.hash_expires[db.to_int()].set(key, m)
      m
    }
  }
  map.set(field, deadline_ms)
}

///|
pub fn MiniStore::get_hash_field_expire(
  self : MiniStore,
  db : Int32,
  key : String,
  field : String,
) -> Int64? {
  if !self.valid_db(db) {
    return None
  }
  match self.hash_expires[db.to_int()].get(key) {
    Some(m) => m.get(field)
    None => None
  }
}

///|
pub fn MiniStore::clear_hash_field_expire(
  self : MiniStore,
  db : Int32,
  key : String,
  field : String,
) -> Bool {
  if !self.valid_db(db) {
    return false
  }
  match self.hash_expires[db.to_int()].get(key) {
    Some(m) =>
      if m.get(field) is Some(_) {
        m.remove(field)
        true
      } else {
        false
      }
    None => false
  }
}
