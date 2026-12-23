///|
/// Where a URL given to `Navigate` or `Load` leads.
priv enum Target {
  /// A page of the same program: only the address changes.
  Inside
  /// Anything else that is safe to open.
  Outside
  /// Not a URL to follow, such as `javascript:...`.
  Refused
}

///|
fn target_of(pattern : String, url : String) -> Target {
  // Browsers drop tabs and newlines, which would hide `//` or a scheme.
  guard url.iter().all(c => c >= ' ') else { return Refused }
  let lower = url.to_lower()
  if lower.has_prefix("https://") || lower.has_prefix("http://") {
    return Outside
  }
  if url.has_prefix("?") {
    return Inside
  }
  guard url.has_prefix("/") && !url.has_prefix("//") && !url.has_prefix("/\\") else {
    return Refused
  }
  if match_path(pattern, split_url(url).0) is Some(_) {
    Inside
  } else {
    Outside
  }
}

///|
/// The frame that makes the browser follow a URL, if it may. With `stay`, pages
/// of the same program only change the address.
fn navigation_frame(pattern : String, url : String, stay~ : Bool) -> String? {
  match target_of(pattern, url) {
    Refused => {
      println("ratatosk: refused to navigate to \{url}")
      None
    }
    Inside if stay => Some(@live.push_frame(url))
    _ => Some(@live.load_frame(url))
  }
}
