///|
fn string_to_bytes_mut(text : String) -> Array[Byte] {
  let encoded = @encoding/utf8.encode(text)
  let out : Array[Byte] = Array(capacity=encoded.length())
  for i in 0..<encoded.length() {
    out.push(encoded[i])
  }
  out
}

///|
fn bytes_mut_to_string(bytes : Array[Byte]) -> String {
  let fixed = FixedArray::makei(bytes.length(), i => bytes[i])
  let b = fixed.unsafe_reinterpret_as_bytes()
  @encoding/utf8.decode(b) catch {
    _ => {
      let sb = StringBuilder()
      for byte in bytes {
        sb.write_char(byte.to_int().unsafe_to_char())
      }
      sb.to_string()
    }
  }
}

///|
fn popcount_byte(byte : Byte) -> Int32 {
  let mut v = byte.to_int()
  let mut count = 0
  while v != 0 {
    count += v & 1
    v = v >> 1
  }
  count
}

///|
fn execute_bitmap(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let command = args[0].to_upper()
  if args.length() < 2 {
    return err("ERR wrong number of arguments")
  }
  match command {
    "SETBIT" => {
      if args.length() != 4 {
        return err("ERR wrong number of arguments")
      }
      let offset = match parse_int(args[2]) {
        Some(o) if o >= 0 => o
        _ => return err("ERR bit offset is not an integer or out of range")
      }
      let bit = match parse_int(args[3]) {
        Some(0) => 0
        Some(1) => 1
        _ => return err("ERR bit is not an integer or out of range")
      }
      let bytes = string_to_bytes_mut(store.get(ctx.db, args[1]).unwrap_or(""))
      let byte_idx = offset / 8
      let bit_idx = 7 - offset % 8
      while bytes.length() <= byte_idx {
        bytes.push(b'\x00')
      }
      let old_byte = bytes[byte_idx].to_int()
      let old_bit = (old_byte >> bit_idx) & 1
      let new_byte = if bit == 1 {
        old_byte | (1 << bit_idx)
      } else {
        old_byte & (0xFF ^ (1 << bit_idx))
      }
      bytes[byte_idx] = new_byte.to_byte()
      store.set(ctx.db, args[1], bytes_mut_to_string(bytes))
      integer(old_bit)
    }
    "GETBIT" => {
      if args.length() != 3 {
        return err("ERR wrong number of arguments")
      }
      let offset = match parse_int(args[2]) {
        Some(o) if o >= 0 => o
        _ => return err("ERR bit offset is not an integer or out of range")
      }
      let bytes = string_to_bytes_mut(store.get(ctx.db, args[1]).unwrap_or(""))
      let byte_idx = offset / 8
      let bit_idx = 7 - offset % 8
      if byte_idx >= bytes.length() {
        integer(0)
      } else {
        integer((bytes[byte_idx].to_int() >> bit_idx) & 1)
      }
    }
    "BITCOUNT" => {
      let bytes = string_to_bytes_mut(store.get(ctx.db, args[1]).unwrap_or(""))
      if bytes.is_empty() {
        return integer(0)
      }
      let mut start = 0
      let mut end = bytes.length() - 1
      if args.length() >= 4 {
        start = parse_int(args[2]).unwrap_or(0)
        end = parse_int(args[3]).unwrap_or(bytes.length() - 1)
        if start < 0 {
          start += bytes.length()
        }
        if end < 0 {
          end += bytes.length()
        }
        if start < 0 {
          start = 0
        }
        if end >= bytes.length() {
          end = bytes.length() - 1
        }
      }
      let mut total = 0
      if start <= end {
        for i in start..<=end {
          total += popcount_byte(bytes[i])
        }
      }
      integer(total)
    }
    "BITPOS" => {
      if args.length() < 3 {
        return err("ERR wrong number of arguments")
      }
      let target = match parse_int(args[2]) {
        Some(0) => 0
        Some(1) => 1
        _ => return err("ERR The bit argument must be 1 or 0.")
      }
      let bytes = string_to_bytes_mut(store.get(ctx.db, args[1]).unwrap_or(""))
      if bytes.is_empty() {
        return integer(if target == 1 { -1 } else { 0 })
      }
      let mut start = 0
      let mut end = bytes.length() - 1
      let has_end = args.length() >= 5
      if args.length() >= 4 {
        start = parse_int(args[3]).unwrap_or(0)
        if start < 0 {
          start += bytes.length()
        }
        if start < 0 {
          start = 0
        }
      }
      if has_end {
        end = parse_int(args[4]).unwrap_or(bytes.length() - 1)
        if end < 0 {
          end += bytes.length()
        }
        if end >= bytes.length() {
          end = bytes.length() - 1
        }
      }
      if start <= end && start < bytes.length() {
        for byte_i in start..<=end {
          let b = bytes[byte_i].to_int()
          for bit_i in 0..<8 {
            let v = (b >> (7 - bit_i)) & 1
            if v == target {
              return integer(byte_i * 8 + bit_i)
            }
          }
        }
      }
      if target == 0 && !has_end {
        integer(bytes.length() * 8)
      } else {
        integer(-1)
      }
    }
    "BITOP" => {
      if args.length() < 4 {
        return err("ERR wrong number of arguments")
      }
      let op = args[1].to_upper()
      let dest = args[2]
      let src_bytes : Array[Array[Byte]] = []
      let mut max_len = 0
      for i in 3..<args.length() {
        let b = string_to_bytes_mut(store.get(ctx.db, args[i]).unwrap_or(""))
        if b.length() > max_len {
          max_len = b.length()
        }
        src_bytes.push(b)
      }
      if max_len == 0 {
        ignore(store.del(ctx.db, [dest]))
        return integer(0)
      }
      let out : Array[Byte] = Array(capacity=max_len)
      for i in 0..<max_len {
        let mut acc = if i < src_bytes[0].length() {
          src_bytes[0][i].to_int()
        } else {
          0
        }
        if op == "NOT" {
          acc = acc ^ 0xFF
        } else {
          for s in 1..<src_bytes.length() {
            let v = if i < src_bytes[s].length() {
              src_bytes[s][i].to_int()
            } else {
              0
            }
            if op == "AND" {
              acc = acc & v
            } else if op == "OR" {
              acc = acc | v
            } else if op == "XOR" {
              acc = acc ^ v
            }
          }
        }
        out.push(acc.to_byte())
      }
      store.set(ctx.db, dest, bytes_mut_to_string(out))
      integer(max_len)
    }
    "BITFIELD" | "BITFIELD_RO" => {
      let bytes = string_to_bytes_mut(store.get(ctx.db, args[1]).unwrap_or(""))
      let results : Array[@redis.RedisValue] = []
      let mut i = 2
      let mut modified = false
      while i < args.length() {
        let sub = args[i].to_upper()
        if sub == "GET" && i + 2 < args.length() {
          let offset = parse_int(args[i + 2]).unwrap_or(0)
          let byte_idx = offset / 8
          let val = if byte_idx < bytes.length() {
            bytes[byte_idx].to_int()
          } else {
            0
          }
          results.push(integer(val))
          i += 3
        } else if sub == "SET" && i + 3 < args.length() {
          let offset = parse_int(args[i + 2]).unwrap_or(0)
          let val = parse_int(args[i + 3]).unwrap_or(0)
          let byte_idx = offset / 8
          while bytes.length() <= byte_idx {
            bytes.push(b'\x00')
          }
          let old = bytes[byte_idx].to_int()
          bytes[byte_idx] = (val & 0xFF).to_byte()
          modified = true
          results.push(integer(old))
          i += 4
        } else if sub == "INCRBY" && i + 3 < args.length() {
          let offset = parse_int(args[i + 2]).unwrap_or(0)
          let delta = parse_int(args[i + 3]).unwrap_or(0)
          let byte_idx = offset / 8
          while bytes.length() <= byte_idx {
            bytes.push(b'\x00')
          }
          let next = (bytes[byte_idx].to_int() + delta) & 0xFF
          bytes[byte_idx] = next.to_byte()
          modified = true
          results.push(integer(next))
          i += 4
        } else if sub == "OVERFLOW" && i + 1 < args.length() {
          i += 2
        } else {
          i += 1
        }
      }
      if modified {
        store.set(ctx.db, args[1], bytes_mut_to_string(bytes))
      }
      array(results)
    }
    _ => err("ERR unknown bitmap command")
  }
}
