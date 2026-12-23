///|
/// Everything `init` may know. `path` is the real path of the page, and `None`
/// is returned if it does not fit the route `pattern`.
///
/// Cookies and headers are those of `req`, which may be the page's request or
/// its socket's.
fn params_of(
  req : @moonback.Request,
  pattern : String,
  path : StringView,
  search : StringView?,
) -> @live.Params? {
  guard match_path(pattern, path) is Some(names) else { return None }
  let headers : Map[String, String] = Map([])
  for entry in req.headers.iter() {
    headers[entry.0.to_lower()] = entry.1
  }
  let url = "/" +
    trim_slashes(path) +
    (match search {
      Some(s) => "?" + s.to_owned()
      None => ""
    })
  Some(
    @live.Params(
      url~,
      path=names,
      query=parse_query(search.unwrap_or("")),
      cookies=req.cookie().copy(),
      headers~,
    ),
  )
}

///|
/// Splits a path with an optional query, as reported by the browser.
fn split_url(url : StringView) -> (StringView, StringView?) {
  let url = match url.split_once("#") {
    Some((before, _)) => before
    None => url
  }
  match url.split_once("?") {
    Some((path, search)) => (path, Some(search))
    None => (url, None)
  }
}

///|
/// Matches a path against a route the way MoonBack's router does: repeated and
/// trailing slashes do not matter. Returns the decoded parameters.
fn match_path(pattern : StringView, path : StringView) -> Map[String, String]? {
  let pattern = segments(pattern)
  let path = segments(path)
  guard pattern.length() == path.length() else { return None }
  let names : Map[String, String] = Map([])
  for i, want in pattern {
    if want.has_prefix(":") {
      names[want[1:].to_owned()] = percent_decode(path[i])
    } else if want != path[i] {
      return None
    }
  }
  Some(names)
}

///|
fn segments(path : StringView) -> Array[StringView] {
  path.split("/").filter(s => !s.is_empty()).collect()
}

///|
/// The first value wins if a name is repeated.
fn parse_query(search : StringView) -> Map[String, String] {
  let query : Map[String, String] = Map([])
  for pair in search.split("&") {
    guard !pair.is_empty() else { continue }
    let (name, value) = match pair.split_once("=") {
      Some(both) => both
      None => (pair, "")
    }
    let decode = (s : StringView) => {
      percent_decode(s.to_owned().replace_all(old="+", new=" "))
    }
    let name = decode(name)
    if !query.contains(name) {
      query[name] = decode(value)
    }
  }
  query
}

///|
/// The path without slashes in front. A URL starting with `//` or `/\` names
/// another site, but the router ignores repeated slashes, so such paths do
/// reach us and must not be used as they are.
fn trim_slashes(path : StringView) -> String {
  let mut start = 0
  while start < path.length() && path[start] is ('/' | '\\') {
    start += 1
  }
  path[start:].to_owned()
}

///|
/// The URL prefix for the script and socket of the page at this path. They live
/// below the page's real path, so that the socket gets the same parameters.
fn base_of(path : StringView) -> String {
  let path = trim_slashes(path)
  let mut end = path.length()
  while end > 0 && path[end - 1] is '/' {
    end -= 1
  }
  if end == 0 {
    "/_rt"
  } else {
    "/" + path[:end].to_owned() + "/_rt"
  }
}

///|
/// Malformed escapes are kept as they are.
fn percent_decode(s : StringView) -> String {
  let bytes = @utf8.encode(s)
  let out = @buffer.Buffer()
  let mut i = 0
  while i < bytes.length() {
    if bytes[i] == b'%' &&
      i + 2 < bytes.length() &&
      hex_value(bytes[i + 1]) is Some(hi) &&
      hex_value(bytes[i + 2]) is Some(lo) {
      out.write_byte((hi * 16 + lo).to_byte())
      i += 3
    } else {
      out.write_byte(bytes[i])
      i += 1
    }
  }
  @utf8.decode_lossy(out.to_bytes())
}

///|
fn hex_value(b : Byte) -> Int32? {
  match b {
    b'0'..<=b'9' => Some(b.to_int() - 48)
    b'a'..<=b'f' => Some(b.to_int() - 87)
    b'A'..<=b'F' => Some(b.to_int() - 55)
    _ => None
  }
}
