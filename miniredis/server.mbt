///|
pub struct MiniServer {
  priv tcp : @socket.TcpServer
  priv store : MiniStore
  priv password : String?
  priv username : String?
  priv bound_host : String
  priv bound_port : Int32
}

///|
/// In-memory Redis server API for tests. It executes commands without opening
/// a TCP socket unless `start` is used explicitly.
pub struct MiniRedis {
  priv store : MiniStore
  priv ctx : MiniContext
}

///|
#alias(new)
pub fn MiniRedis::MiniRedis() -> MiniRedis {
  { store: MiniStore::MiniStore(), ctx: MiniContext::MiniContext(), }
}

///|
pub fn MiniRedis::send(
  self : MiniRedis,
  args : Array[String],
) -> @redis.RedisValue {
  self.store.execute(self.ctx, args)
}

///|
pub impl @redis.RedisMemoryBackend for MiniRedis with fn execute(self, args) {
  self.send(args)
}

///|
pub impl @redis.RedisHost for MiniRedis with fn memory_backend(self) {
  Some(self as &@redis.RedisMemoryBackend)
}

///|
pub impl @redis.RedisHost for MiniRedis with fn hostname(_) {
  ""
}

///|
/// Create a normal moonbit-redis `Client` connected directly to this in-memory
/// Redis instance. No TCP socket or server address is required.
pub fn MiniRedis::client(
  self : MiniRedis,
) -> @redis.Client raise @redis.ConnectError {
  @redis.Client::memory(self)
}

///|
pub fn MiniRedis::reset(self : MiniRedis) -> Unit {
  self.store.flushall()
}

///|
pub fn MiniRedis::close(self : MiniRedis) -> Unit {
  self.reset()
}

///|
pub async fn MiniServer::start(
  host~ : String = "127.0.0.1",
  port~ : Int32 = 0,
  username? : String,
  password? : String,
) -> MiniServer {
  let tcp = @socket.TcpServer(
    @socket.Addr::parse("\{host}:\{port}"),
    dual_stack=false,
    reuse_addr=true,
  )
  let actual_port = tcp.addr.port()
  {
    tcp,
    store: MiniStore::MiniStore(),
    password,
    username,
    bound_host: host,
    bound_port: actual_port,
  }
}

///|
pub fn MiniServer::host(self : MiniServer) -> String {
  self.bound_host
}

///|
pub fn MiniServer::port(self : MiniServer) -> Int32 {
  self.bound_port
}

///|
pub fn MiniServer::addr(self : MiniServer) -> String {
  "\{self.bound_host}:\{self.bound_port}"
}

///|
pub fn MiniServer::reset(self : MiniServer) -> Unit {
  self.store.flushall()
}

///|
pub fn MiniServer::close(self : MiniServer) -> Unit {
  self.tcp.close()
}

///|
pub fn MiniServer::send(
  self : MiniServer,
  args : Array[String],
) -> @redis.RedisValue {
  self.store.execute(MiniContext::MiniContext(), args)
}

///|
/// Connect a real TCP `@redis.Client` to this running `MiniServer`.
pub async fn MiniServer::connect(
  self : MiniServer,
  db? : Int32,
) -> @redis.Client {
  @redis.Client(
    self.bound_host,
    port=self.bound_port,
    username?=self.username,
    password?=self.password,
    db?,
  )
}

///|
fn parse_inline_command(line : String) -> Array[String] {
  let args : Array[String] = []
  for part in line.split(" ") {
    let token = part.to_owned().trim().to_owned()
    if token != "" {
      args.push(token)
    }
  }
  args
}

///|
pub async fn MiniServer::run(self : MiniServer) -> Unit {
  self.tcp.run_forever(allow_failure=true) <| ((conn, _addr) => {
    let ctx = MiniContext::MiniContext()
    if self.password is None {
      ctx.authenticated = true
    } else {
      ctx.authenticated = false
    }
    while true {
      match conn.read_until("\r\n") {
        None => break
        Some(header) => {
          if header.length() == 0 {
            continue
          }
          let args : Array[String] = if header[0:1] != "*" {
            parse_inline_command(header)
          } else {
            let count_text = header[1:header.length()].to_owned()
            let count = Some(@string.parse_int(count_text)) catch { _ => None }
            match count {
              None => {
                conn.write(encode_redis_value(err("ERR invalid array header")))
                break
              }
              Some(n) if n < 0 => {
                conn.write(encode_redis_value(err("ERR invalid array header")))
                break
              }
              Some(n) => {
                let parsed_args : Array[String] = []
                let mut invalid = false
                let mut i = 0
                while i < n {
                  match conn.read_until("\r\n") {
                    None => {
                      invalid = true
                      break
                    }
                    Some(length_line) => {
                      if length_line.length() == 0 || length_line[0:1] != "$" {
                        invalid = true
                        break
                      }
                      let length = Some(
                        @string.parse_int(
                          length_line[1:length_line.length()].to_owned(),
                        ),
                      ) catch {
                        _ => None
                      }
                      match length {
                        None => {
                          invalid = true
                          break
                        }
                        Some(payload_length) if payload_length < 0 => {
                          invalid = true
                          break
                        }
                        Some(payload_length) => {
                          let payload = conn.read_exactly(payload_length + 2)
                          let body = payload[0:payload_length]
                          parsed_args.push(@encoding/utf8.decode(body))
                        }
                      }
                    }
                  }
                  i += 1
                }
                if invalid {
                  conn.write(
                    encode_redis_value(err("ERR invalid RESP request")),
                  )
                  break
                }
                parsed_args
              }
            }
          }
          if args.is_empty() {
            continue
          }
          let cmd_upper = args[0].to_upper()
          let response = execute_connection_command(self, ctx, args)
          conn.write(encode_redis_value(response))
          if cmd_upper == "QUIT" {
            break
          }
          if cmd_upper == "SHUTDOWN" {
            self.tcp.close()
            break
          }
        }
      }
    }
  })
}

///|
fn check_auth(
  server : MiniServer,
  supplied_username : String?,
  supplied_password : String?,
) -> Bool {
  let password_ok = match server.password {
    None => true
    Some(expected) => supplied_password is Some(actual) && actual == expected
  }
  let username_ok = match server.username {
    None => supplied_username is None || supplied_username is Some("default")
    Some(expected) => supplied_username is Some(actual) && actual == expected
  }
  password_ok && username_ok
}

///|
fn execute_connection_command(
  server : MiniServer,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  if args.length() == 0 {
    return err("ERR empty command")
  }
  let command = args[0].to_upper()
  if command == "AUTH" {
    let supplied_password = if args.length() == 2 {
      Some(args[1])
    } else if args.length() == 3 {
      Some(args[2])
    } else {
      None
    }
    let supplied_username = if args.length() == 3 {
      Some(args[1])
    } else {
      None
    }
    if check_auth(server, supplied_username, supplied_password) {
      ctx.authenticated = true
      simple("OK")
    } else {
      err("WRONGPASS invalid username-password pair")
    }
  } else if command == "HELLO" {
    let mut i = 1
    while i < args.length() {
      if args[i].to_upper() == "AUTH" && i + 2 < args.length() {
        if check_auth(server, Some(args[i + 1]), Some(args[i + 2])) {
          ctx.authenticated = true
        } else {
          return err("WRONGPASS invalid username-password pair")
        }
        i += 3
      } else {
        i += 1
      }
    }
    if !ctx.authenticated {
      err("NOAUTH Authentication required")
    } else {
      server.store.execute(ctx, args)
    }
  } else if !ctx.authenticated && command != "QUIT" {
    err("NOAUTH Authentication required")
  } else {
    server.store.execute(ctx, args)
  }
}
