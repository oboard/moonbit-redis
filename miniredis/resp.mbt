///|
fn append_ascii_int(buf : StringBuilder, value : Int64) -> Unit {
  buf.write_string(value.to_string())
}

///|
fn append_resp_string(buf : StringBuilder, value : String) -> Unit {
  let bytes = @encoding/utf8.encode(value)
  buf.write_string("$")
  append_ascii_int(buf, bytes.length().to_int64())
  buf.write_string("\r\n")
  buf.write_string(value)
  buf.write_string("\r\n")
}

///|
pub fn encode_redis_value(value : @redis.RedisValue) -> Bytes {
  let buf = StringBuilder()
  fn encode(value : @redis.RedisValue, buf : StringBuilder) -> Unit {
    match value {
      @redis.RedisValue::SimpleString(text) => {
        buf.write_string("+")
        buf.write_string(text)
        buf.write_string("\r\n")
      }
      @redis.RedisValue::Error(text) => {
        buf.write_string("-")
        buf.write_string(text)
        buf.write_string("\r\n")
      }
      @redis.RedisValue::Integer(number) => {
        buf.write_string(":")
        buf.write_string(number.to_string())
        buf.write_string("\r\n")
      }
      @redis.RedisValue::BulkString(None) => buf.write_string("$-1\r\n")
      @redis.RedisValue::BulkString(Some(text)) => append_resp_string(buf, text)
      @redis.RedisValue::Array(items) => {
        buf.write_string("*")
        append_ascii_int(buf, items.length().to_int64())
        buf.write_string("\r\n")
        for item in items {
          encode(item, buf)
        }
      }
    }
  }
  encode(value, buf)
  @encoding/utf8.encode(buf.to_string())
}

///|
pub fn simple(text : String) -> @redis.RedisValue {
  @redis.RedisValue::SimpleString(text)
}

///|
pub fn err(text : String) -> @redis.RedisValue {
  @redis.RedisValue::Error(text)
}

///|
pub fn integer(number : Int32) -> @redis.RedisValue {
  @redis.RedisValue::Integer(number)
}

///|
pub fn bulk(text : String?) -> @redis.RedisValue {
  @redis.RedisValue::BulkString(text)
}

///|
pub fn array(items : Array[@redis.RedisValue]) -> @redis.RedisValue {
  @redis.RedisValue::Array(items)
}
