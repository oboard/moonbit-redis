///|
fn append_resp_string(buf : StringBuilder, value : String) -> Unit {
  let bytes = @encoding/utf8.encode(value)
  buf <+ "$\{bytes.length()}\r\n\{value}\r\n"
}

///|
pub fn encode_redis_value(value : @redis.RedisValue) -> Bytes {
  let buf = StringBuilder()
  fn encode(value : @redis.RedisValue, buf : StringBuilder) -> Unit {
    match value {
      SimpleString(text) => buf <+ "+\{text}\r\n"
      Error(text) => buf <+ "-\{text}\r\n"
      Integer(number) => buf <+ ":\{number.to_string()}\r\n"
      BulkString(None) => buf <+ "$-1\r\n"
      BulkString(Some(text)) => append_resp_string(buf, text)
      Array(items) => {
        buf <+ "*\{items.length().to_string()}\r\n"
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
  SimpleString(text)
}

///|
pub fn err(text : String) -> @redis.RedisValue {
  Error(text)
}

///|
pub fn integer(number : Int32) -> @redis.RedisValue {
  Integer(number)
}

///|
pub fn bulk(text : String?) -> @redis.RedisValue {
  BulkString(text)
}

///|
pub fn array(items : Array[@redis.RedisValue]) -> @redis.RedisValue {
  Array(items)
}