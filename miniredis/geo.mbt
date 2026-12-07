///|
const EARTH_RADIUS_METERS : Double = 6372797.560856

///|
fn deg_to_rad(deg : Double) -> Double {
  deg * @math.PI / 180.0
}

///|
fn haversine_meters(
  lon1 : Double,
  lat1 : Double,
  lon2 : Double,
  lat2 : Double,
) -> Double {
  let dlat = deg_to_rad(lat2 - lat1)
  let dlon = deg_to_rad(lon2 - lon1)
  let rlat1 = deg_to_rad(lat1)
  let rlat2 = deg_to_rad(lat2)
  let sin_dlat = @math.sin(dlat / 2.0)
  let sin_dlon = @math.sin(dlon / 2.0)
  let a = sin_dlat * sin_dlat +
    @math.cos(rlat1) * @math.cos(rlat2) * sin_dlon * sin_dlon
  let c = 2.0 * @math.asin(a.min(1.0).sqrt())
  EARTH_RADIUS_METERS * c
}

///|
fn meters_to_unit(meters : Double, unit : String) -> Double {
  match unit.to_lower() {
    "km" => meters / 1000.0
    "mi" => meters / 1609.344
    "ft" => meters / 0.3048
    _ => meters
  }
}

///|
fn unit_to_meters(value : Double, unit : String) -> Double {
  match unit.to_lower() {
    "km" => value * 1000.0
    "mi" => value * 1609.344
    "ft" => value * 0.3048
    _ => value
  }
}

///|
fn encode_geohash(lon : Double, lat : Double) -> String {
  let alphabet = "0123456789bcdefghjkmnpqrstuvwxyz"
  let mut min_lon = -180.0
  let mut max_lon = 180.0
  let mut min_lat = -85.05112878
  let mut max_lat = 85.05112878
  let mut is_lon = true
  let mut bit = 0
  let mut ch = 0
  let sb = StringBuilder()
  while sb.to_string().length() < 11 {
    if is_lon {
      let mid = (min_lon + max_lon) / 2.0
      if lon >= mid {
        ch = (ch << 1) | 1
        min_lon = mid
      } else {
        ch = ch << 1
        max_lon = mid
      }
    } else {
      let mid = (min_lat + max_lat) / 2.0
      if lat >= mid {
        ch = (ch << 1) | 1
        min_lat = mid
      } else {
        ch = ch << 1
        max_lat = mid
      }
    }
    is_lon = !is_lon
    bit += 1
    if bit == 5 {
      sb.write_char(alphabet[ch].to_int().unsafe_to_char())
      bit = 0
      ch = 0
    }
  }
  sb.to_string()
}

///|
fn execute_geo(
  store : MiniStore,
  ctx : MiniContext,
  args : Array[String],
) -> @redis.RedisValue {
  let command = args[0].to_upper()
  if args.length() < 2 {
    return err("ERR wrong number of arguments")
  }
  let geo = match store.data(ctx.db, args[1]) {
    Some(MiniGeo(values)) => values
    _ => @hashmap.HashMap([])
  }
  match command {
    "GEOADD" => {
      if args.length() < 5 {
        return err("ERR wrong number of arguments")
      }
      let mut i = 2
      let mut nx = false
      let mut xx = false
      let mut ch = false
      while i < args.length() {
        let opt = args[i].to_upper()
        if opt == "NX" {
          nx = true
          i += 1
        } else if opt == "XX" {
          xx = true
          i += 1
        } else if opt == "CH" {
          ch = true
          i += 1
        } else {
          break
        }
      }
      if (args.length() - i) % 3 != 0 {
        return err("ERR syntax error")
      }
      let mut changed = 0
      while i + 2 < args.length() {
        match (parse_double(args[i]), parse_double(args[i + 1])) {
          (Some(lon), Some(lat)) => {
            let name = args[i + 2]
            let exists = geo.get(name) is Some(_)
            if (nx && exists) || (xx && !exists) {
              i += 3
              continue
            }
            geo.set(name, (lon, lat))
            if !exists || ch {
              changed += 1
            }
          }
          _ => return err("ERR value is not a valid float")
        }
        i += 3
      }
      store.set_data(ctx.db, args[1], MiniGeo(geo))
      integer(changed)
    }
    "GEOPOS" => {
      let out : Array[@redis.RedisValue] = []
      for i in 2..<args.length() {
        match geo.get(args[i]) {
          Some((lon, lat)) =>
            out.push(
              array([bulk(Some(lon.to_string())), bulk(Some(lat.to_string()))]),
            )
          None => out.push(bulk(None))
        }
      }
      array(out)
    }
    "GEODIST" => {
      if args.length() < 4 {
        return err("ERR wrong number of arguments")
      }
      let unit = if args.length() >= 5 { args[4] } else { "m" }
      match (geo.get(args[2]), geo.get(args[3])) {
        (Some((lon1, lat1)), Some((lon2, lat2))) => {
          let dist = meters_to_unit(
            haversine_meters(lon1, lat1, lon2, lat2),
            unit,
          )
          bulk(Some(dist.to_string()))
        }
        _ => bulk(None)
      }
    }
    "GEOHASH" => {
      let out : Array[@redis.RedisValue] = []
      for i in 2..<args.length() {
        match geo.get(args[i]) {
          Some((lon, lat)) => out.push(bulk(Some(encode_geohash(lon, lat))))
          None => out.push(bulk(None))
        }
      }
      array(out)
    }
    "GEORADIUS" | "GEORADIUS_RO" => {
      if args.length() < 6 {
        return err("ERR wrong number of arguments")
      }
      match
        (parse_double(args[2]), parse_double(args[3]), parse_double(args[4])) {
        (Some(lon), Some(lat), Some(radius)) => {
          let max_m = unit_to_meters(radius, args[5])
          geo_search_radius(geo, lon, lat, max_m)
        }
        _ => err("ERR value is not a valid float")
      }
    }
    "GEORADIUSBYMEMBER" | "GEORADIUSBYMEMBER_RO" => {
      if args.length() < 5 {
        return err("ERR wrong number of arguments")
      }
      match (geo.get(args[2]), parse_double(args[3])) {
        (Some((lon, lat)), Some(radius)) => {
          let max_m = unit_to_meters(radius, args[4])
          geo_search_radius(geo, lon, lat, max_m)
        }
        (None, _) => err("ERR could not decode requested zset member")
        _ => err("ERR value is not a valid float")
      }
    }
    "GEOSEARCH" | "GEOSEARCHSTORE" => {
      let is_store = command == "GEOSEARCHSTORE"
      let key_idx = if is_store { 2 } else { 1 }
      if args.length() <= key_idx + 2 {
        return err("ERR wrong number of arguments")
      }
      let src_geo = match store.data(ctx.db, args[key_idx]) {
        Some(MiniGeo(values)) => values
        _ => @hashmap.HashMap([])
      }
      let mut center : (Double, Double)? = None
      let mut radius_m : Double? = None
      let mut box_w_m : Double? = None
      let mut box_h_m : Double? = None
      let mut withdist = false
      let mut unit = "m"
      let mut i = key_idx + 1
      while i < args.length() {
        let opt = args[i].to_upper()
        if opt == "FROMMEMBER" && i + 1 < args.length() {
          center = src_geo.get(args[i + 1])
          i += 2
        } else if opt == "FROMLONLAT" && i + 2 < args.length() {
          match (parse_double(args[i + 1]), parse_double(args[i + 2])) {
            (Some(lon), Some(lat)) => center = Some((lon, lat))
            _ => ()
          }
          i += 3
        } else if opt == "BYRADIUS" && i + 2 < args.length() {
          unit = args[i + 2]
          match parse_double(args[i + 1]) {
            Some(r) => radius_m = Some(unit_to_meters(r, unit))
            None => ()
          }
          i += 3
        } else if opt == "BYBOX" && i + 3 < args.length() {
          unit = args[i + 3]
          match (parse_double(args[i + 1]), parse_double(args[i + 2])) {
            (Some(w), Some(h)) => {
              box_w_m = Some(unit_to_meters(w, unit))
              box_h_m = Some(unit_to_meters(h, unit))
            }
            _ => ()
          }
          i += 4
        } else if opt == "WITHDIST" {
          withdist = true
          i += 1
        } else {
          i += 1
        }
      }
      let (clon, clat) = match center {
        Some(c) => c
        None => return if is_store { integer(0) } else { array([]) }
      }
      let matched : Array[(String, Double, (Double, Double))] = []
      for name, coord in src_geo.iter2() {
        let (mlon, mlat) = coord
        let dist = haversine_meters(clon, clat, mlon, mlat)
        let keep = match (radius_m, box_w_m, box_h_m) {
          (Some(rm), _, _) => dist <= rm
          (_, Some(wm), Some(hm)) => {
            let dy = haversine_meters(clon, clat, clon, mlat)
            let dx = haversine_meters(clon, clat, mlon, clat)
            dx <= wm / 2.0 && dy <= hm / 2.0
          }
          _ => true
        }
        if keep {
          matched.push((name, dist, coord))
        }
      }
      matched.sort_by(fn(a, b) {
        if a.1 < b.1 {
          -1
        } else if a.1 > b.1 {
          1
        } else {
          0
        }
      })
      if is_store {
        let dest_geo : @hashmap.HashMap[String, (Double, Double)] = @hashmap.HashMap([],
        )
        for item in matched {
          dest_geo.set(item.0, item.2)
        }
        if dest_geo.is_empty() {
          ignore(store.del(ctx.db, [args[1]]))
        } else {
          store.set_data(ctx.db, args[1], MiniGeo(dest_geo))
        }
        integer(dest_geo.length())
      } else {
        let out : Array[@redis.RedisValue] = []
        for item in matched {
          if withdist {
            out.push(
              array([
                bulk(Some(item.0)),
                bulk(Some(meters_to_unit(item.1, unit).to_string())),
              ]),
            )
          } else {
            out.push(bulk(Some(item.0)))
          }
        }
        array(out)
      }
    }
    _ => err("ERR unknown geo command")
  }
}

///|
fn geo_search_radius(
  geo : @hashmap.HashMap[String, (Double, Double)],
  lon : Double,
  lat : Double,
  max_meters : Double,
) -> @redis.RedisValue {
  let matched : Array[(String, Double)] = []
  for name, coord in geo.iter2() {
    let dist = haversine_meters(lon, lat, coord.0, coord.1)
    if dist <= max_meters {
      matched.push((name, dist))
    }
  }
  matched.sort_by(fn(a, b) {
    if a.1 < b.1 {
      -1
    } else if a.1 > b.1 {
      1
    } else {
      0
    }
  })
  array(matched.map(item => bulk(Some(item.0))))
}
