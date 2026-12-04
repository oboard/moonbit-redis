///|
pub(all) enum Bit {
  Zero
  One
}

///|
pub extend Bit with Show::{to_string, output}

///|
pub(all) enum BitFieldEncoding {
  U8
  U16
  U32
  U64
  I8
  I16
  I32
  I64
}

///|
pub extend BitFieldEncoding with Show::{to_string, output}

///|
pub(all) enum BitFieldOperation {
  Get(encoding~ : BitFieldEncoding, offset~ : Int32)
  Set(encoding~ : BitFieldEncoding, offset~ : Int32, value~ : Bit)
  Incrby(encoding~ : BitFieldEncoding, offset~ : Int32, value~ : Int32)
  Overflow(behavior~ : String)
}

///|
pub impl Show for BitFieldEncoding with fn output(self, logger : &Logger) -> Unit {
  logger.write_string(self.to_string())
}

///|
pub impl Show for BitFieldEncoding with fn to_string(self) -> String {
  match self {
    U8 => "u8"
    U16 => "u16"
    U32 => "u32"
    U64 => "u64"
    I8 => "i8"
    I16 => "i16"
    I32 => "i32"
    I64 => "i64"
  }
}

///|
pub fn BitFieldOperation::to_array(self : BitFieldOperation) -> Array[String] {
  match self {
    Get(encoding~, offset~) => ["GET", encoding.to_string(), offset.to_string()]
    Set(encoding~, offset~, value~) =>
      ["SET", encoding.to_string(), offset.to_string(), value.to_string()]
    Incrby(encoding~, offset~, value~) =>
      ["INCRBY", encoding.to_string(), offset.to_string(), value.to_string()]
    Overflow(behavior~) => ["OVERFLOW", behavior]
  }
}

///|
pub impl Show for Bit with fn output(self : Bit, logger : &Logger) -> Unit {
  logger.write_string(self.to_string())
}

///|
pub impl Show for Bit with fn to_string(self : Bit) -> String {
  match self {
    Zero => "0"
    One => "1"
  }
}

// ============ 位操作命令 ============

///|
pub async fn Client::setbit(
  self : Client,
  key : String,
  offset : Int32,
  value : Bit,
) -> RedisInt {
  self.send(["SETBIT", key, offset.to_string(), value.to_string()]).to_int()
}

///|
pub async fn Client::getbit(
  self : Client,
  key : String,
  offset : Int32,
) -> RedisInt {
  self.send(["GETBIT", key, offset.to_string()]).to_int()
}

///|
pub async fn Client::bitcount(self : Client, key : String) -> RedisInt {
  self.send(["BITCOUNT", key]).to_int()
}

///|
pub async fn Client::bitcount_range(
  self : Client,
  key : String,
  start : Int32,
  end : Int32,
) -> RedisInt {
  self.send(["BITCOUNT", key, start.to_string(), end.to_string()]).to_int()
}

///|
pub async fn Client::bitfield(
  self : Client,
  key : String,
  operations : Array[BitFieldOperation],
) -> RedisArray {
  let args : Array[String] = []
  args.push("BITFIELD")
  args.push(key)
  for operation in operations {
    args.append(operation.to_array())
  }
  self.send(args).to_array()
}

///|
pub async fn Client::bitfield_ro(
  self : Client,
  key : String,
  operations : Array[String],
) -> RedisArray {
  let args = ["BITFIELD_RO", key, ..operations]
  self.send(args).to_array()
}

///|
pub async fn Client::bitop(
  self : Client,
  operation : String,
  destkey : String,
  keys : Array[String],
) -> RedisInt {
  let args = ["BITOP", operation, destkey, ..keys]
  self.send(args).to_int()
}

///|
pub async fn Client::bitpos(self : Client, key : String, bit : Bit) -> RedisInt {
  self.send(["BITPOS", key, bit.to_string()]).to_int()
}

///|
pub async fn Client::bitpos_range(
  self : Client,
  key : String,
  bit : Bit,
  start : Int32,
  end : Int32,
) -> RedisInt {
  self
  .send(["BITPOS", key, bit.to_string(), start.to_string(), end.to_string()])
  .to_int()
}
