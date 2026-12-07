///|
fn execute_getex(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() < 2 {
    return err("ERR wrong number of arguments")
  }
  let val = store.get(ctx.db, args[1])
  if val is None {
    return bulk(None)
  }
  let mut i = 2
  while i < args.length() {
    let opt = args[i].to_upper()
    if opt == "EX" && i + 1 < args.length() {
      match parse_int64(args[i + 1]) {
        Some(s) => ignore(store.expire(ctx.db, args[1], s * 1000))
        None => return err("ERR invalid expire time")
      }
      i += 2
    } else if opt == "PX" && i + 1 < args.length() {
      match parse_int64(args[i + 1]) {
        Some(ms) => ignore(store.expire(ctx.db, args[1], ms))
        None => return err("ERR invalid expire time")
      }
      i += 2
    } else if opt == "EXAT" && i + 1 < args.length() {
      match parse_int64(args[i + 1]) {
        Some(ts) => ignore(store.expire_at(ctx.db, args[1], ts * 1000))
        None => return err("ERR invalid expire time")
      }
      i += 2
    } else if opt == "PXAT" && i + 1 < args.length() {
      match parse_int64(args[i + 1]) {
        Some(ts) => ignore(store.expire_at(ctx.db, args[1], ts))
        None => return err("ERR invalid expire time")
      }
      i += 2
    } else if opt == "PERSIST" {
      ignore(store.persist(ctx.db, args[1]))
      i += 1
    } else {
      return err("ERR syntax error")
    }
  }
  bulk(val)
}

///|
fn execute_lcs(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() < 3 {
    return err("ERR wrong number of arguments")
  }
  let s1 = store.get(ctx.db, args[1]).unwrap_or("")
  let s2 = store.get(ctx.db, args[2]).unwrap_or("")
  let a = @encoding/utf8.encode(s1)
  let b = @encoding/utf8.encode(s2)
  let m = a.length()
  let n = b.length()
  let dp = Array::makei(m + 1, _ => Array::make(n + 1, 0))
  for i in 1..<=m {
    for j in 1..<=n {
      if a[i - 1] == b[j - 1] {
        dp[i][j] = dp[i - 1][j - 1] + 1
      } else {
        dp[i][j] = dp[i - 1][j].max(dp[i][j - 1])
      }
    }
  }
  let mut want_len = false
  let mut want_idx = false
  for opt in args[3:] {
    let up = opt.to_upper()
    if up == "LEN" {
      want_len = true
    } else if up == "IDX" {
      want_idx = true
    }
  }
  if want_len {
    return integer(dp[m][n])
  }
  if want_idx {
    return array([
      bulk(Some("matches")),
      array([]),
      bulk(Some("len")),
      integer(dp[m][n]),
    ])
  }
  let lcs_bytes : Array[Byte] = []
  let mut i = m
  let mut j = n
  while i > 0 && j > 0 {
    if a[i - 1] == b[j - 1] {
      lcs_bytes.push(a[i - 1])
      i -= 1
      j -= 1
    } else if dp[i - 1][j] >= dp[i][j - 1] {
      i -= 1
    } else {
      j -= 1
    }
  }
  lcs_bytes.rev_in_place()
  bulk(Some(bytes_mut_to_string(lcs_bytes)))
}

///|
fn execute_hll(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let command = args[0].to_upper()
  match command {
    "PFADD" => {
      if args.length() < 2 {
        return err("ERR wrong number of arguments")
      }
      let set = match store.data(ctx.db, args[1]) {
        Some(MiniHll(s)) => s
        _ => @hashset.HashSet([])
      }
      let mut modified = false
      for i in 2..<args.length() {
        if !set.contains(args[i]) {
          set.insert(args[i])
          modified = true
        }
      }
      store.set_data(ctx.db, args[1], MiniHll(set))
      integer(if modified { 1 } else { 0 })
    }
    "PFCOUNT" => {
      if args.length() < 2 {
        return err("ERR wrong number of arguments")
      }
      let union : @hashset.HashSet[String] = @hashset.HashSet([])
      for i in 1..<args.length() {
        match store.data(ctx.db, args[i]) {
          Some(MiniHll(s)) =>
            for item in s {
              union.insert(item)
            }
          _ => ()
        }
      }
      integer(union.length())
    }
    "PFMERGE" => {
      if args.length() < 2 {
        return err("ERR wrong number of arguments")
      }
      let merged : @hashset.HashSet[String] = match
        store.data(ctx.db, args[1]) {
        Some(MiniHll(s)) => {
          let copy : @hashset.HashSet[String] = @hashset.HashSet([])
          for item in s {
            copy.insert(item)
          }
          copy
        }
        _ => @hashset.HashSet([])
      }
      for i in 2..<args.length() {
        match store.data(ctx.db, args[i]) {
          Some(MiniHll(s)) =>
            for item in s {
              merged.insert(item)
            }
          _ => ()
        }
      }
      store.set_data(ctx.db, args[1], MiniHll(merged))
      simple("OK")
    }
    "PFDEBUG" => simple("OK")
    "PFSELFTEST" => simple("OK")
    _ => err("ERR unknown hyperloglog command")
  }
}

///|
fn execute_hash_extra(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let command = args[0].to_upper()
  if args.length() < 2 {
    return err("ERR wrong number of arguments")
  }
  store.prune_hash_fields(ctx.db, args[1])
  let hash = match store.data(ctx.db, args[1]) {
    Some(MiniHash(values)) => values
    _ => @hashmap.HashMap([])
  }
  match command {
    "HRANDFIELD" => {
      let keys : Array[String] = []
      for k in hash.keys() {
        keys.push(k)
      }
      if args.length() == 2 {
        return bulk(keys.get(0))
      }
      let count = parse_int(args[2]).unwrap_or(1)
      let withvalues = args.length() >= 4 && args[3].to_upper() == "WITHVALUES"
      let out : Array[@redis.RedisValue] = []
      let n = if count < 0 { -count } else { count.min(keys.length()) }
      if !keys.is_empty() {
        for i in 0..<n {
          let k = keys[i % keys.length()]
          out.push(bulk(Some(k)))
          if withvalues {
            out.push(bulk(hash.get(k)))
          }
        }
      }
      array(out)
    }
    "HSCAN" => {
      let mut pattern = "*"
      let mut novalues = false
      let mut i = 3
      while i < args.length() {
        let opt = args[i].to_upper()
        if opt == "MATCH" && i + 1 < args.length() {
          pattern = args[i + 1]
          i += 2
        } else if opt == "COUNT" && i + 1 < args.length() {
          i += 2
        } else if opt == "NOVALUES" {
          novalues = true
          i += 1
        } else {
          i += 1
        }
      }
      let items : Array[@redis.RedisValue] = []
      for k, v in hash.iter2() {
        if glob_match(pattern, k) {
          items.push(bulk(Some(k)))
          if !novalues {
            items.push(bulk(Some(v)))
          }
        }
      }
      array([bulk(Some("0")), array(items)])
    }
    "HGETDEL" => {
      let fields = parse_fields_clause(args, 2)
      let out : Array[@redis.RedisValue] = []
      for f in fields {
        let val = hash.get(f)
        out.push(bulk(val))
        if val is Some(_) {
          hash.remove(f)
          ignore(store.clear_hash_field_expire(ctx.db, args[1], f))
        }
      }
      if hash.is_empty() {
        ignore(store.del(ctx.db, [args[1]]))
      } else {
        store.set_data(ctx.db, args[1], MiniHash(hash))
      }
      array(out)
    }
    "HGETEX" => {
      let mut expire_deadline : Int64? = None
      let mut persist = false
      let mut fields_start = 2
      let mut i = 2
      while i < args.length() {
        let opt = args[i].to_upper()
        if opt == "FIELDS" {
          fields_start = i
          break
        } else if opt == "EX" && i + 1 < args.length() {
          if parse_int64(args[i + 1]) is Some(s) {
            expire_deadline = Some(@async.now() + s * 1000)
          }
          i += 2
        } else if opt == "PX" && i + 1 < args.length() {
          if parse_int64(args[i + 1]) is Some(ms) {
            expire_deadline = Some(@async.now() + ms)
          }
          i += 2
        } else if opt == "EXAT" && i + 1 < args.length() {
          if parse_int64(args[i + 1]) is Some(ts) {
            expire_deadline = Some(ts * 1000)
          }
          i += 2
        } else if opt == "PXAT" && i + 1 < args.length() {
          if parse_int64(args[i + 1]) is Some(ts) {
            expire_deadline = Some(ts)
          }
          i += 2
        } else if opt == "PERSIST" {
          persist = true
          i += 1
        } else {
          i += 1
        }
      }
      let fields = parse_fields_clause(args, fields_start)
      let out : Array[@redis.RedisValue] = []
      for f in fields {
        let val = hash.get(f)
        out.push(bulk(val))
        if val is Some(_) {
          if persist {
            ignore(store.clear_hash_field_expire(ctx.db, args[1], f))
          } else if expire_deadline is Some(dl) {
            store.set_hash_field_expire(ctx.db, args[1], f, dl)
          }
        }
      }
      array(out)
    }
    "HSETEX" => {
      let mut expire_deadline : Int64? = None
      let mut fnx = false
      let mut fxx = false
      let mut fields_start = 2
      let mut i = 2
      while i < args.length() {
        let opt = args[i].to_upper()
        if opt == "FIELDS" {
          fields_start = i
          break
        } else if opt == "FNX" {
          fnx = true
          i += 1
        } else if opt == "FXX" {
          fxx = true
          i += 1
        } else if opt == "EX" && i + 1 < args.length() {
          if parse_int64(args[i + 1]) is Some(s) {
            expire_deadline = Some(@async.now() + s * 1000)
          }
          i += 2
        } else if opt == "PX" && i + 1 < args.length() {
          if parse_int64(args[i + 1]) is Some(ms) {
            expire_deadline = Some(@async.now() + ms)
          }
          i += 2
        } else if opt == "EXAT" && i + 1 < args.length() {
          if parse_int64(args[i + 1]) is Some(ts) {
            expire_deadline = Some(ts * 1000)
          }
          i += 2
        } else if opt == "PXAT" && i + 1 < args.length() {
          if parse_int64(args[i + 1]) is Some(ts) {
            expire_deadline = Some(ts)
          }
          i += 2
        } else {
          i += 1
        }
      }
      let pairs = parse_fields_clause(args, fields_start)
      let mut idx = 0
      while idx + 1 < pairs.length() {
        let exists = hash.get(pairs[idx]) is Some(_)
        if (fnx && exists) || (fxx && !exists) {
          return integer(0)
        }
        idx += 2
      }
      idx = 0
      while idx + 1 < pairs.length() {
        hash.set(pairs[idx], pairs[idx + 1])
        if expire_deadline is Some(dl) {
          store.set_hash_field_expire(ctx.db, args[1], pairs[idx], dl)
        }
        idx += 2
      }
      store.set_data(ctx.db, args[1], MiniHash(hash))
      integer(1)
    }
    "HEXPIRE" | "HPEXPIRE" | "HEXPIREAT" | "HPEXPIREAT" => {
      if args.length() < 5 {
        return err("ERR wrong number of arguments")
      }
      let amount = match parse_int64(args[2]) {
        Some(v) => v
        None => return err("ERR value is not an integer or out of range")
      }
      let deadline = match command {
        "HEXPIRE" => @async.now() + amount * 1000
        "HPEXPIRE" => @async.now() + amount
        "HEXPIREAT" => amount * 1000
        _ => amount
      }
      let mut fields_start = 3
      while fields_start < args.length() &&
            args[fields_start].to_upper() != "FIELDS" {
        fields_start += 1
      }
      let fields = parse_fields_clause(args, fields_start)
      let out : Array[@redis.RedisValue] = []
      for f in fields {
        if hash.get(f) is None {
          out.push(integer(-2))
        } else if deadline <= @async.now() {
          hash.remove(f)
          ignore(store.clear_hash_field_expire(ctx.db, args[1], f))
          out.push(integer(2))
        } else {
          store.set_hash_field_expire(ctx.db, args[1], f, deadline)
          out.push(integer(1))
        }
      }
      if hash.is_empty() {
        ignore(store.del(ctx.db, [args[1]]))
      } else {
        store.set_data(ctx.db, args[1], MiniHash(hash))
      }
      array(out)
    }
    "HTTL" | "HPTTL" | "HEXPIRETIME" | "HPEXPIRETIME" => {
      let fields = parse_fields_clause(args, 2)
      let out : Array[@redis.RedisValue] = []
      let now = @async.now()
      for f in fields {
        if hash.get(f) is None {
          out.push(integer(-2))
        } else {
          match store.get_hash_field_expire(ctx.db, args[1], f) {
            None => out.push(integer(-1))
            Some(dl) => {
              let val = match command {
                "HTTL" => (dl - now).max(0) / 1000
                "HPTTL" => (dl - now).max(0)
                "HEXPIRETIME" => dl / 1000
                _ => dl
              }
              out.push(integer(val.to_int()))
            }
          }
        }
      }
      array(out)
    }
    "HPERSIST" => {
      let fields = parse_fields_clause(args, 2)
      let out : Array[@redis.RedisValue] = []
      for f in fields {
        if hash.get(f) is None {
          out.push(integer(-2))
        } else if store.clear_hash_field_expire(ctx.db, args[1], f) {
          out.push(integer(1))
        } else {
          out.push(integer(-1))
        }
      }
      array(out)
    }
    _ => err("ERR unknown hash command")
  }
}

///|
fn parse_fields_clause(args : Array[String], start : Int32) -> Array[String] {
  if start < args.length() && args[start].to_upper() == "FIELDS" {
    if start + 2 <= args.length() {
      return args[start + 2:].to_owned()
    }
    return []
  }
  if start < args.length() {
    args[start:].to_owned()
  } else {
    []
  }
}

///|
fn execute_list_extra(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let command = args[0].to_upper()
  match command {
    "LPOS" => {
      if args.length() < 3 {
        return err("ERR wrong number of arguments")
      }
      let values = match store.data(ctx.db, args[1]) {
        Some(MiniList(list)) => list
        _ => []
      }
      let target = args[2]
      for i in 0..<values.length() {
        if values[i] == target {
          return integer(i)
        }
      }
      bulk(None)
    }
    "LMPOP" | "BLMPOP" => {
      let offset = if command == "BLMPOP" { 1 } else { 0 }
      if args.length() < 4 + offset {
        return err("ERR wrong number of arguments")
      }
      let numkeys = parse_int(args[1 + offset]).unwrap_or(0)
      let dir_idx = 2 + offset + numkeys
      let from_right = dir_idx < args.length() &&
        args[dir_idx].to_upper() == "RIGHT"
      for i in 0..<numkeys {
        let key = args[2 + offset + i]
        match store.data(ctx.db, key) {
          Some(MiniList(list)) if !list.is_empty() => {
            let copy = list.copy()
            let val = if from_right {
              copy.pop().unwrap_or("")
            } else {
              copy.remove(0)
            }
            if copy.is_empty() {
              ignore(store.del(ctx.db, [key]))
            } else {
              store.set_data(ctx.db, key, MiniList(copy))
            }
            return array([bulk(Some(key)), array([bulk(Some(val))])])
          }
          _ => ()
        }
      }
      bulk(None)
    }
    "BLPOP" | "BRPOP" => {
      if args.length() < 3 {
        return err("ERR wrong number of arguments")
      }
      let from_right = command == "BRPOP"
      for i in 1..<(args.length() - 1) {
        let key = args[i]
        match store.data(ctx.db, key) {
          Some(MiniList(list)) if !list.is_empty() => {
            let copy = list.copy()
            let val = if from_right {
              copy.pop().unwrap_or("")
            } else {
              copy.remove(0)
            }
            if copy.is_empty() {
              ignore(store.del(ctx.db, [key]))
            } else {
              store.set_data(ctx.db, key, MiniList(copy))
            }
            return array([bulk(Some(key)), bulk(Some(val))])
          }
          _ => ()
        }
      }
      bulk(None)
    }
    "BRPOPLPUSH" | "BLMOVE" => {
      let source = match store.data(ctx.db, args[1]) {
        Some(MiniList(list)) => list.copy()
        _ => []
      }
      execute_move_list(store, ctx, args, source)
    }
    _ => err("ERR unknown list command")
  }
}

///|
fn execute_set_extra(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let command = args[0].to_upper()
  match command {
    "SINTERCARD" => {
      if args.length() < 3 {
        return err("ERR wrong number of arguments")
      }
      let numkeys = parse_int(args[1]).unwrap_or(0)
      if numkeys <= 0 || args.length() < 2 + numkeys {
        return err("ERR wrong number of arguments")
      }
      let first = match store.data(ctx.db, args[2]) {
        Some(MiniSet(values)) => values.to_array()
        _ => []
      }
      let mut count = 0
      for value in first {
        let mut keep = true
        for i in 1..<numkeys {
          let other = match store.data(ctx.db, args[2 + i]) {
            Some(MiniSet(values)) => values
            _ => @hashset.HashSet([])
          }
          if !other.contains(value) {
            keep = false
            break
          }
        }
        if keep {
          count += 1
        }
      }
      integer(count)
    }
    "SSCAN" => {
      if args.length() < 3 {
        return err("ERR wrong number of arguments")
      }
      let mut pattern = "*"
      let mut i = 3
      while i + 1 < args.length() {
        if args[i].to_upper() == "MATCH" {
          pattern = args[i + 1]
        }
        i += 2
      }
      let set = match store.data(ctx.db, args[1]) {
        Some(MiniSet(values)) => values.to_array()
        _ => []
      }
      let out : Array[@redis.RedisValue] = []
      for item in set {
        if glob_match(pattern, item) {
          out.push(bulk(Some(item)))
        }
      }
      array([bulk(Some("0")), array(out)])
    }
    _ => err("ERR unknown set command")
  }
}

///|
fn lex_in_range(name : String, min : String, max : String) -> Bool {
  let min_ok = if min == "-" {
    true
  } else if min.has_prefix("[") {
    name >= min[1:].to_owned()
  } else if min.has_prefix("(") {
    name > min[1:].to_owned()
  } else {
    name >= min
  }
  let max_ok = if max == "+" {
    true
  } else if max.has_prefix("[") {
    name <= max[1:].to_owned()
  } else if max.has_prefix("(") {
    name < max[1:].to_owned()
  } else {
    name <= max
  }
  min_ok && max_ok
}

///|
fn execute_zset_extra(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let command = args[0].to_upper()
  if args.length() < 2 {
    return err("ERR wrong number of arguments")
  }
  let zset = match store.data(ctx.db, args[1]) {
    Some(MiniZSet(values)) => values
    _ => @hashmap.HashMap([])
  }
  match command {
    "ZRANGEBYSCORE" | "ZREVRANGEBYSCORE" => {
      if args.length() < 4 {
        return err("ERR wrong number of arguments")
      }
      let is_rev = command == "ZREVRANGEBYSCORE"
      let min = if is_rev { args[3] } else { args[2] }
      let max = if is_rev { args[2] } else { args[3] }
      let withscores = args.iter().any(fn(a) { a.to_upper() == "WITHSCORES" })
      let mut entries = zset_sorted(zset).filter(e => {
        score_in_range(e.1, min, max)
      })
      if is_rev {
        entries = entries.rev()
      }
      let out : Array[@redis.RedisValue] = []
      for e in entries {
        out.push(bulk(Some(e.0)))
        if withscores {
          out.push(bulk(Some(e.1.to_string())))
        }
      }
      array(out)
    }
    "ZRANGEBYLEX" | "ZREVRANGEBYLEX" => {
      if args.length() < 4 {
        return err("ERR wrong number of arguments")
      }
      let is_rev = command == "ZREVRANGEBYLEX"
      let min = if is_rev { args[3] } else { args[2] }
      let max = if is_rev { args[2] } else { args[3] }
      let mut entries = zset_sorted(zset).filter(e => {
        lex_in_range(e.0, min, max)
      })
      if is_rev {
        entries = entries.rev()
      }
      array(entries.map(e => bulk(Some(e.0))))
    }
    "ZLEXCOUNT" => {
      if args.length() != 4 {
        return err("ERR wrong number of arguments")
      }
      integer(
        zset_sorted(zset)
        .filter(e => lex_in_range(e.0, args[2], args[3]))
        .length(),
      )
    }
    "ZREMRANGEBYLEX" => {
      if args.length() != 4 {
        return err("ERR wrong number of arguments")
      }
      let mut removed = 0
      for e in zset_sorted(zset) {
        if lex_in_range(e.0, args[2], args[3]) {
          zset.remove(e.0)
          removed += 1
        }
      }
      if zset.is_empty() {
        ignore(store.del(ctx.db, [args[1]]))
      } else {
        store.set_data(ctx.db, args[1], MiniZSet(zset))
      }
      integer(removed)
    }
    "ZRANGESTORE" => {
      if args.length() < 5 {
        return err("ERR wrong number of arguments")
      }
      let src = match store.data(ctx.db, args[2]) {
        Some(MiniZSet(v)) => v
        _ => @hashmap.HashMap([])
      }
      let sorted = zset_sorted(src)
      let start = normalize_list_index(
        parse_int(args[3]).unwrap_or(0),
        sorted.length(),
      )
      let stop = normalize_list_index(
        parse_int(args[4]).unwrap_or(-1),
        sorted.length(),
      )
      let dst : @hashmap.HashMap[String, Double] = @hashmap.HashMap([])
      if start <= stop && start < sorted.length() {
        let end_idx = stop.min(sorted.length() - 1)
        for i in start..<=end_idx {
          dst.set(sorted[i].0, sorted[i].1)
        }
      }
      if dst.is_empty() {
        ignore(store.del(ctx.db, [args[1]]))
      } else {
        store.set_data(ctx.db, args[1], MiniZSet(dst))
      }
      integer(dst.length())
    }
    "ZDIFF"
    | "ZDIFFSTORE"
    | "ZINTER"
    | "ZINTERSTORE"
    | "ZINTERCARD"
    | "ZUNION"
    | "ZUNIONSTORE" => execute_zset_algebra(store, ctx, args)
    "ZMPOP" | "BZMPOP" => {
      let offset = if command == "BZMPOP" { 1 } else { 0 }
      if args.length() < 4 + offset {
        return err("ERR wrong number of arguments")
      }
      let numkeys = parse_int(args[1 + offset]).unwrap_or(0)
      let dir_idx = 2 + offset + numkeys
      let is_max = dir_idx < args.length() && args[dir_idx].to_upper() == "MAX"
      for i in 0..<numkeys {
        let key = args[2 + offset + i]
        match store.data(ctx.db, key) {
          Some(MiniZSet(zs)) if !zs.is_empty() => {
            let sorted = zset_sorted(zs)
            let chosen = if is_max {
              sorted[sorted.length() - 1]
            } else {
              sorted[0]
            }
            zs.remove(chosen.0)
            if zs.is_empty() {
              ignore(store.del(ctx.db, [key]))
            } else {
              store.set_data(ctx.db, key, MiniZSet(zs))
            }
            return array([
              bulk(Some(key)),
              array([
                array([bulk(Some(chosen.0)), bulk(Some(chosen.1.to_string()))]),
              ]),
            ])
          }
          _ => ()
        }
      }
      bulk(None)
    }
    "BZPOPMIN" | "BZPOPMAX" => {
      if args.length() < 3 {
        return err("ERR wrong number of arguments")
      }
      let is_max = command == "BZPOPMAX"
      for i in 1..<(args.length() - 1) {
        let key = args[i]
        match store.data(ctx.db, key) {
          Some(MiniZSet(zs)) if !zs.is_empty() => {
            let sorted = zset_sorted(zs)
            let chosen = if is_max {
              sorted[sorted.length() - 1]
            } else {
              sorted[0]
            }
            zs.remove(chosen.0)
            if zs.is_empty() {
              ignore(store.del(ctx.db, [key]))
            } else {
              store.set_data(ctx.db, key, MiniZSet(zs))
            }
            return array([
              bulk(Some(key)),
              bulk(Some(chosen.0)),
              bulk(Some(chosen.1.to_string())),
            ])
          }
          _ => ()
        }
      }
      bulk(None)
    }
    "ZSCAN" => {
      let mut pattern = "*"
      let mut i = 3
      while i + 1 < args.length() {
        if args[i].to_upper() == "MATCH" {
          pattern = args[i + 1]
        }
        i += 2
      }
      let out : Array[@redis.RedisValue] = []
      for e in zset_sorted(zset) {
        if glob_match(pattern, e.0) {
          out.push(bulk(Some(e.0)))
          out.push(bulk(Some(e.1.to_string())))
        }
      }
      array([bulk(Some("0")), array(out)])
    }
    _ => err("ERR unknown sorted set command")
  }
}

///|
fn execute_zset_algebra(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let command = args[0].to_upper()
  let is_store = command.has_suffix("STORE")
  let is_card = command == "ZINTERCARD"
  let numkeys_idx = if is_store { 2 } else { 1 }
  if args.length() <= numkeys_idx {
    return err("ERR wrong number of arguments")
  }
  let numkeys = parse_int(args[numkeys_idx]).unwrap_or(0)
  if numkeys <= 0 || args.length() < numkeys_idx + 1 + numkeys {
    return err("ERR wrong number of arguments")
  }
  let keys : Array[String] = []
  for i in 0..<numkeys {
    keys.push(args[numkeys_idx + 1 + i])
  }
  let withscores = args.iter().any(fn(a) { a.to_upper() == "WITHSCORES" })
  let result : @hashmap.HashMap[String, Double] = @hashmap.HashMap([])
  if command.has_prefix("ZUNION") {
    for k in keys {
      match store.data(ctx.db, k) {
        Some(MiniZSet(zs)) =>
          for m, s in zs.iter2() {
            let prev = result.get(m).unwrap_or(0.0)
            result.set(m, prev + s)
          }
        _ => ()
      }
    }
  } else if command.has_prefix("ZINTER") {
    match store.data(ctx.db, keys[0]) {
      Some(MiniZSet(first)) =>
        for m, s in first.iter2() {
          let mut sum = s
          let mut keep = true
          for i in 1..<keys.length() {
            match store.data(ctx.db, keys[i]) {
              Some(MiniZSet(other)) =>
                match other.get(m) {
                  Some(os) => sum += os
                  None => {
                    keep = false
                    break
                  }
                }
              _ => {
                keep = false
                break
              }
            }
          }
          if keep {
            result.set(m, sum)
          }
        }
      _ => ()
    }
  } else {
    // ZDIFF / ZDIFFSTORE
    match store.data(ctx.db, keys[0]) {
      Some(MiniZSet(first)) =>
        for m, s in first.iter2() {
          let mut excluded = false
          for i in 1..<keys.length() {
            match store.data(ctx.db, keys[i]) {
              Some(MiniZSet(other)) =>
                if other.get(m) is Some(_) {
                  excluded = true
                  break
                }
              _ => ()
            }
          }
          if !excluded {
            result.set(m, s)
          }
        }
      _ => ()
    }
  }
  if is_card {
    return integer(result.length())
  }
  if is_store {
    if result.is_empty() {
      ignore(store.del(ctx.db, [args[1]]))
    } else {
      store.set_data(ctx.db, args[1], MiniZSet(result))
    }
    integer(result.length())
  } else {
    let out : Array[@redis.RedisValue] = []
    for e in zset_sorted(result) {
      out.push(bulk(Some(e.0)))
      if withscores {
        out.push(bulk(Some(e.1.to_string())))
      }
    }
    array(out)
  }
}

///|
fn execute_stream_extra(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let command = args[0].to_upper()
  match command {
    "XREADGROUP" => {
      let mut streams_at = args.length()
      for index in 0..<args.length() {
        if args[index].to_upper() == "STREAMS" {
          streams_at = index
          break
        }
      }
      if streams_at >= args.length() {
        return err("ERR syntax error")
      }
      let split = streams_at + (args.length() - streams_at) / 2
      let out : Array[@redis.RedisValue] = []
      for index in (streams_at + 1)..<split {
        let stream_key = args[index]
        let id = args[split + index - streams_at - 1]
        let messages = stream_entries(store.data(ctx.db, stream_key)).filter(entry => {
          id == ">" || stream_id_compare(entry.0, id) > 0
        })
        if !messages.is_empty() {
          out.push(
            array([bulk(Some(stream_key)), array(messages.map(stream_message))]),
          )
        }
      }
      array(out)
    }
    "XSETID" => {
      if args.length() < 3 {
        return err("ERR wrong number of arguments")
      }
      if store.data(ctx.db, args[1]) is None {
        err("ERR no such key")
      } else {
        simple("OK")
      }
    }
    "XACKDEL" | "XDELEX" => {
      if args.length() < 4 {
        return err("ERR wrong number of arguments")
      }
      let mut ids_at = 2
      while ids_at < args.length() && args[ids_at].to_upper() != "IDS" {
        ids_at += 1
      }
      let ids = if ids_at + 2 <= args.length() {
        args[ids_at + 2:].to_owned()
      } else {
        []
      }
      let mut entries = stream_entries(store.data(ctx.db, args[1]))
      let out : Array[@redis.RedisValue] = []
      for id in ids {
        let existed = entries.iter().any(fn(e) { e.0 == id })
        if existed {
          entries = entries.filter(e => e.0 != id)
          out.push(integer(1))
        } else {
          out.push(integer(-1))
        }
      }
      if !entries.is_empty() {
        store.set_data(ctx.db, args[1], MiniStream(entries))
      }
      array(out)
    }
    _ => err("ERR unknown stream command")
  }
}

///|
fn execute_object(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() < 3 {
    return err("ERR wrong number of arguments")
  }
  let sub = args[1].to_upper()
  match store.data(ctx.db, args[2]) {
    None => bulk(None)
    Some(data) =>
      match sub {
        "ENCODING" =>
          match data {
            MiniString(_) => bulk(Some("embstr"))
            MiniList(_) => bulk(Some("listpack"))
            MiniHash(_) => bulk(Some("listpack"))
            MiniSet(_) => bulk(Some("hashtable"))
            MiniZSet(_) => bulk(Some("skiplist"))
            MiniStream(_) => bulk(Some("stream"))
            MiniHll(_) => bulk(Some("raw"))
            MiniGeo(_) => bulk(Some("skiplist"))
            MiniJson(_) => bulk(Some("ReJSON-RL"))
          }
        "REFCOUNT" => integer(1)
        "IDLETIME" => integer(0)
        "FREQ" => integer(1)
        _ => err("ERR unknown OBJECT subcommand")
      }
  }
}

///|
fn execute_client_cmd(
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() < 2 {
    return err("ERR wrong number of arguments")
  }
  match args[1].to_upper() {
    "ID" => integer(1)
    "GETNAME" => bulk(ctx.client_name)
    "SETNAME" =>
      if args.length() == 3 {
        ctx.client_name = if args[2] == "" { None } else { Some(args[2]) }
        simple("OK")
      } else {
        err("ERR wrong number of arguments")
      }
    "LIST" | "INFO" => {
      let name = ctx.client_name.unwrap_or("")
      bulk(
        Some(
          "id=1 addr=127.0.0.1:0 laddr=127.0.0.1:0 name=" +
          name +
          " db=" +
          ctx.db.to_string(),
        ),
      )
    }
    "GETREDIR" => integer(-1)
    "TRACKINGINFO" => array([bulk(Some("flags")), array([bulk(Some("off"))])])
    "KILL" | "UNBLOCK" => integer(0)
    _ => simple("OK")
  }
}

///|
fn execute_config(store : MiniStore, args : Array[String]) -> @redis.RedisValue {
  if args.length() < 2 {
    return err("ERR wrong number of arguments")
  }
  match args[1].to_upper() {
    "GET" => {
      let pattern = if args.length() >= 3 { args[2] } else { "*" }
      let out : Array[@redis.RedisValue] = []
      for k, v in store.configs.iter2() {
        if glob_match(pattern, k) {
          out.push(bulk(Some(k)))
          out.push(bulk(Some(v)))
        }
      }
      array(out)
    }
    "SET" =>
      if args.length() >= 4 {
        store.configs.set(args[2], args[3])
        simple("OK")
      } else {
        err("ERR wrong number of arguments")
      }
    "RESETSTAT" | "REWRITE" => simple("OK")
    _ => err("ERR unknown CONFIG subcommand")
  }
}

///|
fn execute_acl(store : MiniStore, args : Array[String]) -> @redis.RedisValue {
  if args.length() < 2 {
    return err("ERR wrong number of arguments")
  }
  match args[1].to_upper() {
    "WHOAMI" => bulk(Some("default"))
    "USERS" => {
      let out : Array[@redis.RedisValue] = []
      for u in store.acl_users.keys() {
        out.push(bulk(Some(u)))
      }
      array(out)
    }
    "LIST" => {
      let out : Array[@redis.RedisValue] = []
      for u, rules in store.acl_users.iter2() {
        out.push(bulk(Some("user " + u + " " + rules.join(" "))))
      }
      array(out)
    }
    "CAT" =>
      array([
        bulk(Some("read")),
        bulk(Some("write")),
        bulk(Some("string")),
        bulk(Some("hash")),
        bulk(Some("list")),
        bulk(Some("set")),
        bulk(Some("sortedset")),
        bulk(Some("stream")),
        bulk(Some("geo")),
        bulk(Some("bitmap")),
        bulk(Some("hyperloglog")),
        bulk(Some("transaction")),
        bulk(Some("scripting")),
        bulk(Some("connection")),
        bulk(Some("server")),
      ])
    "GENPASS" =>
      bulk(
        Some("0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"),
      )
    "GETUSER" =>
      if args.length() >= 3 {
        match store.acl_users.get(args[2]) {
          Some(rules) =>
            array([bulk(Some("flags")), array(rules.map(r => bulk(Some(r))))])
          None => bulk(None)
        }
      } else {
        err("ERR wrong number of arguments")
      }
    "SETUSER" =>
      if args.length() >= 3 {
        let rules = if args.length() > 3 {
          args[3:].to_owned()
        } else {
          ["off"]
        }
        store.acl_users.set(args[2], rules)
        simple("OK")
      } else {
        err("ERR wrong number of arguments")
      }
    "DELUSER" => {
      let mut deleted = 0
      for i in 2..<args.length() {
        if args[i] != "default" && store.acl_users.get(args[i]) is Some(_) {
          store.acl_users.remove(args[i])
          deleted += 1
        }
      }
      integer(deleted)
    }
    "DRYRUN" => simple("OK")
    "LOG" =>
      if args.length() >= 3 && args[2].to_upper() == "RESET" {
        simple("OK")
      } else {
        array([])
      }
    "LOAD" | "SAVE" => simple("OK")
    _ => err("ERR unknown ACL subcommand")
  }
}

///|
fn execute_script(store : MiniStore, args : Array[String]) -> @redis.RedisValue {
  if args.length() < 2 {
    return err("ERR wrong number of arguments")
  }
  match args[1].to_upper() {
    "LOAD" =>
      if args.length() == 3 {
        let sha = simple_script_hash(args[2])
        store.scripts.set(sha, args[2])
        bulk(Some(sha))
      } else {
        err("ERR wrong number of arguments")
      }
    "EXISTS" => {
      let out : Array[@redis.RedisValue] = []
      for i in 2..<args.length() {
        out.push(
          integer(if store.scripts.get(args[i]) is Some(_) { 1 } else { 0 }),
        )
      }
      array(out)
    }
    "FLUSH" => {
      store.scripts.clear()
      simple("OK")
    }
    "KILL" | "DEBUG" => simple("OK")
    _ => err("ERR unknown SCRIPT subcommand")
  }
}

///|
fn simple_script_hash(script : String) -> String {
  let bytes = @encoding/utf8.encode(script)
  let mut h1 : UInt32 = 2166136261U
  let mut h2 : UInt32 = 3735928559U
  for b in bytes {
    h1 = (h1 ^ b.to_uint()) * 16777619U
    h2 = (h2 ^ b.to_uint()) * 2246822519U
  }
  h1.to_string() + h2.to_string()
}

///|
fn crc16_slot(key : String) -> Int32 {
  let target = match (key.find("{"), key.find("}")) {
    (Some(s), Some(e)) if e > s + 1 => key[s + 1:e].to_owned()
    _ => key
  }
  let bytes = @encoding/utf8.encode(target)
  let mut crc : Int32 = 0
  for b in bytes {
    crc = crc ^ (b.to_int() << 8)
    for _ in 0..<8 {
      if (crc & 0x8000) != 0 {
        crc = ((crc << 1) ^ 0x1021) & 0xFFFF
      } else {
        crc = (crc << 1) & 0xFFFF
      }
    }
  }
  crc & 16383
}

///|
fn execute_cluster(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() < 2 {
    return err("ERR wrong number of arguments")
  }
  match args[1].to_upper() {
    "KEYSLOT" =>
      if args.length() == 3 {
        integer(crc16_slot(args[2]))
      } else {
        err("ERR wrong number of arguments")
      }
    "INFO" =>
      bulk(
        Some(
          "cluster_state:ok\r\ncluster_slots_assigned:16384\r\ncluster_slots_ok:16384\r\n",
        ),
      )
    "MYID" => bulk(Some("0000000000000000000000000000000000000001"))
    "MYSHARDID" => bulk(Some("0000000000000000000000000000000000000001"))
    "NODES" =>
      bulk(
        Some(
          "0000000000000000000000000000000000000001 127.0.0.1:6379@16379 myself,master - 0 0 1 connected 0-16383\n",
        ),
      )
    "COUNTKEYSINSLOT" => {
      let slot = parse_int(args.get(2).unwrap_or("-1")).unwrap_or(-1)
      let mut count = 0
      for k in store.keys(ctx.db) {
        if crc16_slot(k) == slot {
          count += 1
        }
      }
      integer(count)
    }
    "GETKEYSINSLOT" => {
      let slot = parse_int(args.get(2).unwrap_or("-1")).unwrap_or(-1)
      let max = parse_int(args.get(3).unwrap_or("10")).unwrap_or(10)
      let out : Array[@redis.RedisValue] = []
      for k in store.keys(ctx.db) {
        if crc16_slot(k) == slot && out.length() < max {
          out.push(bulk(Some(k)))
        }
      }
      array(out)
    }
    "COUNT-FAILURE-REPORTS" => integer(0)
    "SLOTS" | "SHARDS" | "LINKS" | "REPLICAS" | "SLAVES" => array([])
    _ => simple("OK")
  }
}

///|
fn execute_command_cmd(args : Array[String]) -> @redis.RedisValue {
  if args.length() == 1 {
    return array([])
  }
  match args[1].to_upper() {
    "COUNT" => integer(200)
    "LIST" =>
      array([
        bulk(Some("ping")),
        bulk(Some("get")),
        bulk(Some("set")),
        bulk(Some("del")),
        bulk(Some("hset")),
        bulk(Some("lpush")),
        bulk(Some("sadd")),
        bulk(Some("zadd")),
        bulk(Some("xadd")),
      ])
    "GETKEYS" | "GETKEYSANDFLAGS" =>
      if args.length() >= 4 {
        array([bulk(Some(args[3]))])
      } else {
        array([])
      }
    _ => array([])
  }
}
