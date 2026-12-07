///|
fn parse_json_path(path : String) -> Array[String] {
  let trimmed = if path == "$" || path == "." || path == "" {
    ""
  } else if path.has_prefix("$.") {
    path[2:].to_owned()
  } else if path.has_prefix("$") {
    path[1:].to_owned()
  } else if path.has_prefix(".") {
    path[1:].to_owned()
  } else {
    path
  }
  if trimmed == "" {
    return []
  }
  let parts : Array[String] = []
  for part in trimmed.split(".") {
    let s = part.to_owned()
    if s != "" {
      parts.push(s)
    }
  }
  parts
}

///|
fn json_get_path(root : Json, segments : Array[String]) -> Json? {
  let mut current = root
  for seg in segments {
    match current {
      Object(map) =>
        match map.get(seg) {
          Some(next) => current = next
          None => return None
        }
      Array(arr) =>
        match parse_int(seg) {
          Some(idx) => {
            let norm = if idx < 0 { arr.length() + idx } else { idx }
            if norm >= 0 && norm < arr.length() {
              current = arr[norm]
            } else {
              return None
            }
          }
          None => return None
        }
      _ => return None
    }
  }
  Some(current)
}

///|
fn json_set_path(root : Json?, segments : Array[String], value : Json) -> Json? {
  if segments.is_empty() {
    return Some(value)
  }
  let current = match root {
    Some(j) => j
    None => return None
  }
  json_set_path_rec(current, segments, 0, value)
}

///|
fn json_set_path_rec(
  current : Json,
  segments : Array[String],
  index : Int32,
  value : Json,
) -> Json? {
  let seg = segments[index]
  let is_last = index == segments.length() - 1
  match current {
    Object(map) => {
      let next_map : Map[String, Json] = Map([])
      for k, v in map.iter2() {
        next_map.set(k, v)
      }
      if is_last {
        next_map.set(seg, value)
        Some(Json::object(next_map))
      } else {
        match map.get(seg) {
          Some(child) =>
            match json_set_path_rec(child, segments, index + 1, value) {
              Some(updated) => {
                next_map.set(seg, updated)
                Some(Json::object(next_map))
              }
              None => None
            }
          None => None
        }
      }
    }
    Array(arr) =>
      match parse_int(seg) {
        Some(idx) => {
          let norm = if idx < 0 { arr.length() + idx } else { idx }
          if norm < 0 || norm >= arr.length() {
            return None
          }
          let next_arr = arr.copy()
          if is_last {
            next_arr[norm] = value
            Some(Json::array(next_arr))
          } else {
            match json_set_path_rec(arr[norm], segments, index + 1, value) {
              Some(updated) => {
                next_arr[norm] = updated
                Some(Json::array(next_arr))
              }
              None => None
            }
          }
        }
        None => None
      }
    _ => None
  }
}

///|
fn json_del_path(root : Json, segments : Array[String]) -> (Json?, Int32) {
  if segments.is_empty() {
    return (None, 1)
  }
  let (updated, deleted) = json_del_path_rec(root, segments, 0)
  (Some(updated), deleted)
}

///|
fn json_del_path_rec(
  current : Json,
  segments : Array[String],
  index : Int32,
) -> (Json, Int32) {
  let seg = segments[index]
  let is_last = index == segments.length() - 1
  match current {
    Object(map) => {
      let next_map : Map[String, Json] = Map([])
      let mut deleted = 0
      for k, v in map.iter2() {
        if k == seg {
          if is_last {
            deleted = 1
          } else {
            let (child, d) = json_del_path_rec(v, segments, index + 1)
            deleted = d
            next_map.set(k, child)
          }
        } else {
          next_map.set(k, v)
        }
      }
      (Json::object(next_map), deleted)
    }
    Array(arr) =>
      match parse_int(seg) {
        Some(idx) => {
          let norm = if idx < 0 { arr.length() + idx } else { idx }
          if norm < 0 || norm >= arr.length() {
            return (current, 0)
          }
          let next_arr = arr.copy()
          if is_last {
            ignore(next_arr.remove(norm))
            (Json::array(next_arr), 1)
          } else {
            let (child, d) = json_del_path_rec(arr[norm], segments, index + 1)
            next_arr[norm] = child
            (Json::array(next_arr), d)
          }
        }
        None => (current, 0)
      }
    _ => (current, 0)
  }
}

///|
fn json_type_name(val : Json) -> String {
  match val {
    Null => "null"
    True | False => "boolean"
    Number(n, ..) => if n == n.floor() { "integer" } else { "number" }
    String(_) => "string"
    Array(_) => "array"
    Object(_) => "object"
  }
}

///|
fn json_merge_values(base : Json, patch : Json) -> Json {
  match (base, patch) {
    (Object(bmap), Object(pmap)) => {
      let merged : Map[String, Json] = Map([])
      for k, v in bmap.iter2() {
        merged.set(k, v)
      }
      for k, v in pmap.iter2() {
        match v {
          Null => merged.remove(k)
          _ =>
            match merged.get(k) {
              Some(existing) => merged.set(k, json_merge_values(existing, v))
              None => merged.set(k, v)
            }
        }
      }
      Json::object(merged)
    }
    _ => patch
  }
}

///|
fn json_to_resp(val : Json) -> @redis.RedisValue {
  match val {
    Null => bulk(None)
    True => simple("true")
    False => simple("false")
    Number(n, ..) =>
      if n == n.floor() {
        integer(n.to_int())
      } else {
        bulk(Some(n.to_string()))
      }
    String(s) => bulk(Some(s))
    Array(arr) => {
      let out : Array[@redis.RedisValue] = [simple("[")]
      for item in arr {
        out.push(json_to_resp(item))
      }
      array(out)
    }
    Object(map) => {
      let out : Array[@redis.RedisValue] = [simple("{")]
      for k, v in map.iter2() {
        out.push(array([bulk(Some(k)), json_to_resp(v)]))
      }
      array(out)
    }
  }
}

///|
fn execute_json(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let command = args[0].to_upper()
  if args.length() < 2 {
    return err("ERR wrong number of arguments")
  }
  match command {
    "JSON.SET" => {
      if args.length() < 4 {
        return err("ERR wrong number of arguments")
      }
      let parsed = @json.parse(args[3]) catch {
        _ => return err("ERR invalid JSON")
      }
      let segments = parse_json_path(args[2])
      let current = match store.data(ctx.db, args[1]) {
        Some(MiniJson(j)) => Some(j)
        _ => None
      }
      match json_set_path(current, segments, parsed) {
        Some(updated) => {
          store.set_data(ctx.db, args[1], MiniJson(updated))
          simple("OK")
        }
        None => err("ERR path does not exist")
      }
    }
    "JSON.GET" => {
      let path = if args.length() >= 3 { args[2] } else { "$" }
      match store.data(ctx.db, args[1]) {
        Some(MiniJson(root)) =>
          match json_get_path(root, parse_json_path(path)) {
            Some(val) => bulk(Some(val.stringify()))
            None => bulk(None)
          }
        _ => bulk(None)
      }
    }
    "JSON.DEL" | "JSON.FORGET" => {
      let path = if args.length() >= 3 { args[2] } else { "$" }
      match store.data(ctx.db, args[1]) {
        Some(MiniJson(root)) => {
          let (updated, count) = json_del_path(root, parse_json_path(path))
          match updated {
            None => ignore(store.del(ctx.db, [args[1]]))
            Some(j) => store.set_data(ctx.db, args[1], MiniJson(j))
          }
          integer(count)
        }
        _ => integer(0)
      }
    }
    "JSON.TYPE" => {
      let path = if args.length() >= 3 { args[2] } else { "$" }
      match store.data(ctx.db, args[1]) {
        Some(MiniJson(root)) =>
          match json_get_path(root, parse_json_path(path)) {
            Some(val) => bulk(Some(json_type_name(val)))
            None => bulk(None)
          }
        _ => bulk(None)
      }
    }
    "JSON.STRLEN" => {
      let path = if args.length() >= 3 { args[2] } else { "$" }
      match store.data(ctx.db, args[1]) {
        Some(MiniJson(root)) =>
          match json_get_path(root, parse_json_path(path)) {
            Some(String(s)) => integer(s.length())
            _ => bulk(None)
          }
        _ => bulk(None)
      }
    }
    "JSON.STRAPPEND" => {
      if args.length() < 4 {
        return err("ERR wrong number of arguments")
      }
      let segments = parse_json_path(args[2])
      let suffix = match
        (@json.parse(args[3]) catch { _ => Json::string(args[3]) }) {
        String(s) => s
        _ => args[3]
      }
      match store.data(ctx.db, args[1]) {
        Some(MiniJson(root)) =>
          match json_get_path(root, segments) {
            Some(String(s)) => {
              let next = s + suffix
              match json_set_path(Some(root), segments, Json::string(next)) {
                Some(updated) => {
                  store.set_data(ctx.db, args[1], MiniJson(updated))
                  integer(next.length())
                }
                None => err("ERR path does not exist")
              }
            }
            _ => err("ERR value at path is not a string")
          }
        _ => err("ERR key does not exist")
      }
    }
    "JSON.ARRLEN" => {
      let path = if args.length() >= 3 { args[2] } else { "$" }
      match store.data(ctx.db, args[1]) {
        Some(MiniJson(root)) =>
          match json_get_path(root, parse_json_path(path)) {
            Some(Array(arr)) => integer(arr.length())
            _ => bulk(None)
          }
        _ => bulk(None)
      }
    }
    "JSON.ARRAPPEND" => {
      if args.length() < 4 {
        return err("ERR wrong number of arguments")
      }
      let segments = parse_json_path(args[2])
      match store.data(ctx.db, args[1]) {
        Some(MiniJson(root)) =>
          match json_get_path(root, segments) {
            Some(Array(arr)) => {
              let next = arr.copy()
              for i in 3..<args.length() {
                let item = @json.parse(args[i]) catch {
                  _ => return err("ERR invalid JSON")
                }
                next.push(item)
              }
              match json_set_path(Some(root), segments, Json::array(next)) {
                Some(updated) => {
                  store.set_data(ctx.db, args[1], MiniJson(updated))
                  integer(next.length())
                }
                None => err("ERR path does not exist")
              }
            }
            _ => err("ERR value at path is not an array")
          }
        _ => err("ERR key does not exist")
      }
    }
    "JSON.ARRINSERT" => {
      if args.length() < 5 {
        return err("ERR wrong number of arguments")
      }
      let segments = parse_json_path(args[2])
      let raw_idx = parse_int(args[3]).unwrap_or(0)
      match store.data(ctx.db, args[1]) {
        Some(MiniJson(root)) =>
          match json_get_path(root, segments) {
            Some(Array(arr)) => {
              let next = arr.copy()
              let mut idx = if raw_idx < 0 {
                (next.length() + raw_idx).max(0)
              } else {
                raw_idx.min(next.length())
              }
              for i in 4..<args.length() {
                let item = @json.parse(args[i]) catch {
                  _ => return err("ERR invalid JSON")
                }
                next.insert(idx, item)
                idx += 1
              }
              match json_set_path(Some(root), segments, Json::array(next)) {
                Some(updated) => {
                  store.set_data(ctx.db, args[1], MiniJson(updated))
                  integer(next.length())
                }
                None => err("ERR path does not exist")
              }
            }
            _ => err("ERR value at path is not an array")
          }
        _ => err("ERR key does not exist")
      }
    }
    "JSON.ARRPOP" => {
      let path = if args.length() >= 3 { args[2] } else { "$" }
      let raw_idx = if args.length() >= 4 {
        parse_int(args[3]).unwrap_or(-1)
      } else {
        -1
      }
      let segments = parse_json_path(path)
      match store.data(ctx.db, args[1]) {
        Some(MiniJson(root)) =>
          match json_get_path(root, segments) {
            Some(Array(arr)) => {
              if arr.is_empty() {
                return bulk(None)
              }
              let next = arr.copy()
              let idx = if raw_idx < 0 {
                (next.length() + raw_idx).max(0)
              } else {
                raw_idx.min(next.length() - 1)
              }
              let popped = next.remove(idx)
              match json_set_path(Some(root), segments, Json::array(next)) {
                Some(updated) => {
                  store.set_data(ctx.db, args[1], MiniJson(updated))
                  bulk(Some(popped.stringify()))
                }
                None => err("ERR path does not exist")
              }
            }
            _ => bulk(None)
          }
        _ => bulk(None)
      }
    }
    "JSON.ARRTRIM" => {
      if args.length() < 5 {
        return err("ERR wrong number of arguments")
      }
      let segments = parse_json_path(args[2])
      let raw_start = parse_int(args[3]).unwrap_or(0)
      let raw_stop = parse_int(args[4]).unwrap_or(-1)
      match store.data(ctx.db, args[1]) {
        Some(MiniJson(root)) =>
          match json_get_path(root, segments) {
            Some(Array(arr)) => {
              let start = if raw_start < 0 {
                (arr.length() + raw_start).max(0)
              } else {
                raw_start
              }
              let stop = if raw_stop < 0 {
                arr.length() + raw_stop
              } else {
                raw_stop.min(arr.length() - 1)
              }
              let kept : Array[Json] = if start > stop ||
                start >= arr.length() ||
                stop < 0 {
                []
              } else {
                arr[start:stop + 1].to_owned()
              }
              match json_set_path(Some(root), segments, Json::array(kept)) {
                Some(updated) => {
                  store.set_data(ctx.db, args[1], MiniJson(updated))
                  integer(kept.length())
                }
                None => err("ERR path does not exist")
              }
            }
            _ => err("ERR value at path is not an array")
          }
        _ => err("ERR key does not exist")
      }
    }
    "JSON.ARRINDEX" => {
      if args.length() < 4 {
        return err("ERR wrong number of arguments")
      }
      let segments = parse_json_path(args[2])
      let needle = @json.parse(args[3]) catch {
        _ => return err("ERR invalid JSON")
      }
      match store.data(ctx.db, args[1]) {
        Some(MiniJson(root)) =>
          match json_get_path(root, segments) {
            Some(Array(arr)) => {
              let mut start = if args.length() >= 5 {
                parse_int(args[4]).unwrap_or(0)
              } else {
                0
              }
              let mut stop = if args.length() >= 6 {
                parse_int(args[5]).unwrap_or(0)
              } else {
                0
              }
              if start < 0 {
                start = (arr.length() + start).max(0)
              }
              if stop <= 0 {
                stop = arr.length()
              } else if stop > arr.length() {
                stop = arr.length()
              }
              let needle_str = needle.stringify()
              for i in start..<stop {
                if arr[i].stringify() == needle_str {
                  return integer(i)
                }
              }
              integer(-1)
            }
            _ => err("ERR value at path is not an array")
          }
        _ => err("ERR key does not exist")
      }
    }
    "JSON.OBJKEYS" => {
      let path = if args.length() >= 3 { args[2] } else { "$" }
      match store.data(ctx.db, args[1]) {
        Some(MiniJson(root)) =>
          match json_get_path(root, parse_json_path(path)) {
            Some(Object(map)) => {
              let keys : Array[@redis.RedisValue] = []
              for k in map.keys() {
                keys.push(bulk(Some(k)))
              }
              array(keys)
            }
            _ => bulk(None)
          }
        _ => bulk(None)
      }
    }
    "JSON.OBJLEN" => {
      let path = if args.length() >= 3 { args[2] } else { "$" }
      match store.data(ctx.db, args[1]) {
        Some(MiniJson(root)) =>
          match json_get_path(root, parse_json_path(path)) {
            Some(Object(map)) => integer(map.length())
            _ => bulk(None)
          }
        _ => bulk(None)
      }
    }
    "JSON.NUMINCRBY" | "JSON.NUMMULTBY" => {
      if args.length() < 4 {
        return err("ERR wrong number of arguments")
      }
      let segments = parse_json_path(args[2])
      let operand = match parse_double(args[3]) {
        Some(v) => v
        None => return err("ERR value is not a valid number")
      }
      match store.data(ctx.db, args[1]) {
        Some(MiniJson(root)) =>
          match json_get_path(root, segments) {
            Some(Number(cur, ..)) => {
              let next = if command == "JSON.NUMINCRBY" {
                cur + operand
              } else {
                cur * operand
              }
              let next_json = Json::number(next)
              match json_set_path(Some(root), segments, next_json) {
                Some(updated) => {
                  store.set_data(ctx.db, args[1], MiniJson(updated))
                  bulk(Some(next_json.stringify()))
                }
                None => err("ERR path does not exist")
              }
            }
            _ => err("ERR value at path is not a number")
          }
        _ => err("ERR key does not exist")
      }
    }
    "JSON.TOGGLE" => {
      let path = if args.length() >= 3 { args[2] } else { "$" }
      let segments = parse_json_path(path)
      match store.data(ctx.db, args[1]) {
        Some(MiniJson(root)) =>
          match json_get_path(root, segments) {
            Some(True) =>
              match json_set_path(Some(root), segments, Json::boolean(false)) {
                Some(updated) => {
                  store.set_data(ctx.db, args[1], MiniJson(updated))
                  integer(0)
                }
                None => err("ERR path does not exist")
              }
            Some(False) =>
              match json_set_path(Some(root), segments, Json::boolean(true)) {
                Some(updated) => {
                  store.set_data(ctx.db, args[1], MiniJson(updated))
                  integer(1)
                }
                None => err("ERR path does not exist")
              }
            _ => err("ERR value at path is not a boolean")
          }
        _ => err("ERR key does not exist")
      }
    }
    "JSON.CLEAR" => {
      let path = if args.length() >= 3 { args[2] } else { "$" }
      let segments = parse_json_path(path)
      match store.data(ctx.db, args[1]) {
        Some(MiniJson(root)) =>
          match json_get_path(root, segments) {
            Some(Array(_)) =>
              match json_set_path(Some(root), segments, Json::array([])) {
                Some(updated) => {
                  store.set_data(ctx.db, args[1], MiniJson(updated))
                  integer(1)
                }
                None => integer(0)
              }
            Some(Object(_)) =>
              match json_set_path(Some(root), segments, Json::object(Map([]))) {
                Some(updated) => {
                  store.set_data(ctx.db, args[1], MiniJson(updated))
                  integer(1)
                }
                None => integer(0)
              }
            Some(Number(_)) =>
              match json_set_path(Some(root), segments, Json::number(0.0)) {
                Some(updated) => {
                  store.set_data(ctx.db, args[1], MiniJson(updated))
                  integer(1)
                }
                None => integer(0)
              }
            _ => integer(0)
          }
        _ => integer(0)
      }
    }
    "JSON.MERGE" => {
      if args.length() < 4 {
        return err("ERR wrong number of arguments")
      }
      let patch = @json.parse(args[3]) catch {
        _ => return err("ERR invalid JSON")
      }
      let segments = parse_json_path(args[2])
      match store.data(ctx.db, args[1]) {
        Some(MiniJson(root)) =>
          match json_get_path(root, segments) {
            Some(target) => {
              let merged = json_merge_values(target, patch)
              match json_set_path(Some(root), segments, merged) {
                Some(updated) => {
                  store.set_data(ctx.db, args[1], MiniJson(updated))
                  simple("OK")
                }
                None => err("ERR path does not exist")
              }
            }
            None =>
              match json_set_path(Some(root), segments, patch) {
                Some(updated) => {
                  store.set_data(ctx.db, args[1], MiniJson(updated))
                  simple("OK")
                }
                None => err("ERR path does not exist")
              }
          }
        _ =>
          if segments.is_empty() {
            store.set_data(ctx.db, args[1], MiniJson(patch))
            simple("OK")
          } else {
            err("ERR key does not exist")
          }
      }
    }
    "JSON.MGET" => {
      if args.length() < 3 {
        return err("ERR wrong number of arguments")
      }
      let path = args[args.length() - 1]
      let segments = parse_json_path(path)
      let out : Array[@redis.RedisValue] = []
      for i in 1..<(args.length() - 1) {
        match store.data(ctx.db, args[i]) {
          Some(MiniJson(root)) =>
            match json_get_path(root, segments) {
              Some(val) => out.push(bulk(Some(val.stringify())))
              None => out.push(bulk(None))
            }
          _ => out.push(bulk(None))
        }
      }
      array(out)
    }
    "JSON.MSET" => {
      if args.length() < 4 || (args.length() - 1) % 3 != 0 {
        return err("ERR wrong number of arguments")
      }
      let mut i = 1
      while i + 2 < args.length() {
        let key = args[i]
        let path = args[i + 1]
        let parsed = @json.parse(args[i + 2]) catch {
          _ => return err("ERR invalid JSON")
        }
        let segments = parse_json_path(path)
        let current = match store.data(ctx.db, key) {
          Some(MiniJson(j)) => Some(j)
          _ => None
        }
        match json_set_path(current, segments, parsed) {
          Some(updated) => store.set_data(ctx.db, key, MiniJson(updated))
          None => return err("ERR path does not exist")
        }
        i += 3
      }
      simple("OK")
    }
    "JSON.RESP" => {
      let path = if args.length() >= 3 { args[2] } else { "$" }
      match store.data(ctx.db, args[1]) {
        Some(MiniJson(root)) =>
          match json_get_path(root, parse_json_path(path)) {
            Some(val) => json_to_resp(val)
            None => bulk(None)
          }
        _ => bulk(None)
      }
    }
    "JSON.DEBUG" => {
      if args.length() < 3 {
        return err("ERR wrong number of arguments")
      }
      let sub = args[1].to_upper()
      if sub == "MEMORY" {
        let path = if args.length() >= 4 { args[3] } else { "$" }
        match store.data(ctx.db, args[2]) {
          Some(MiniJson(root)) =>
            match json_get_path(root, parse_json_path(path)) {
              Some(val) => integer(val.stringify().length())
              None => integer(0)
            }
          _ => integer(0)
        }
      } else {
        simple("OK")
      }
    }
    _ => err("ERR unknown json command")
  }
}
