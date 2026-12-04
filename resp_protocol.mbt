///|
/// Byte-level RESP2 protocol helpers shared by the socket client and the
/// `parse_redis_response` fallback. A RESP frame counts bytes, never
/// characters, so all of this works on bytes or byte counts.

///|
fn decode_span(data : BytesView, start : Int32, end : Int32) -> String {
  let span = data[start:end]
  try @ascii.decode(span) catch {
    _ => @encoding/utf8.decode_lossy(span)
  } noraise {
    text => text
  }
}

///|
/// Parse a decimal integer straight from ASCII bytes, without allocating an
/// intermediate string. Returns `None` when the span is not a valid integer.
fn parse_int_bytes(data : BytesView, start : Int32, end : Int32) -> Int32? {
  let mut pos = start
  let negative = pos < end && data[pos] == b'-'
  if negative {
    pos += 1
  }
  if pos >= end {
    return None
  }
  let mut value = 0
  while pos < end {
    let digit = data[pos].to_int() - b'0'.to_int()
    if digit < 0 || digit > 9 {
      return None
    }
    value = value * 10 + digit
    pos += 1
  }
  Some(if negative { 0 - value } else { value })
}

///|
/// UTF-8 byte length of a string, computed without allocating.
fn utf8_length_of(text : StringView) -> Int32 {
  let mut total = 0
  for ch in text {
    let code = ch.to_uint()
    total += if code < 0x80 {
      1
    } else if code < 0x800 {
      2
    } else if code < 0x10000 {
      3
    } else {
      4
    }
  }
  total
}

///|
/// Write `value` as ASCII decimal digits; returns the offset just past them.
fn write_int_ascii(buf : FixedArray[Byte], pos : Int32, value : Int32) -> Int32 {
  let negative = value < 0
  let magnitude = if negative { 0 - value } else { value }
  let mut pos = pos
  if negative {
    buf[pos] = b'-'
    pos += 1
  }
  if magnitude == 0 {
    buf[pos] = b'0'
    return pos + 1
  }
  let count = digits_of(magnitude)
  let mut end = pos + count
  let mut remaining = magnitude
  while remaining > 0 {
    end -= 1
    buf[end] = (b'0'.to_int() + remaining % 10).to_byte()
    remaining = remaining / 10
  }
  pos + count
}

///|
fn write_crlf(buf : FixedArray[Byte], pos : Int32) -> Int32 {
  buf[pos] = b'\r'
  buf[pos + 1] = b'\n'
  pos + 2
}

///|
/// Number of decimal digits of a non-negative value.
fn digits_of(value : Int32) -> Int32 {
  if value < 10 {
    1
  } else if value < 100 {
    2
  } else if value < 1000 {
    3
  } else if value < 10000 {
    4
  } else if value < 100000 {
    5
  } else if value < 1000000 {
    6
  } else if value < 10000000 {
    7
  } else if value < 100000000 {
    8
  } else if value < 1000000000 {
    9
  } else {
    10
  }
}

///|
/// Exact byte length of the RESP2 frame for `args`.
fn frame_length(args : Array[String]) -> Int32 {
  let mut total = 1 + digits_of(args.length()) + 2
  for arg in args {
    let len = utf8_length_of(arg)
    total += 1 + digits_of(len) + 2 + len + 2
  }
  total
}

///|
/// Encode one RESP2 array-of-bulk-strings command into `buf`, which must have
/// `frame_length(args)` bytes. The frame is built as bytes directly, so every
/// argument is encoded exactly once.
fn encode_frame(args : Array[String], buf : FixedArray[Byte]) -> Unit {
  let mut pos = 0
  buf[pos] = b'*'
  pos = write_int_ascii(buf, pos + 1, args.length())
  pos = write_crlf(buf, pos)
  for arg in args {
    buf[pos] = b'$'
    let arg_len = utf8_length_of(arg)
    pos = write_int_ascii(buf, pos + 1, arg_len)
    pos = write_crlf(buf, pos)
    if arg_len == arg.length() && arg_len < 1024 {
      for ch in arg {
        pos += buf.set_utf8_char(pos, ch)
      }
    } else {
      let encoded = @encoding/utf8.encode(arg)
      buf.blit_from_bytes(pos, encoded, 0, arg_len)
      pos += arg_len
    }
    pos = write_crlf(buf, pos)
  }
}
