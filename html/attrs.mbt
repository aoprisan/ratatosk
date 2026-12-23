///|
/// A raw attribute.
///
/// Aborts on malformed names and on inline `on*` handlers. URL attributes with
/// a `javascript:` target are replaced by `#blocked`.
pub fn[Msg] attr(name : String, value : String) -> Attr[Msg] {
  guard is_name(name) else {
    abort("ratatosk: invalid attribute name: " + name)
  }
  let lower = name.to_lower()
  guard !lower.has_prefix("on") else {
    abort("ratatosk: use on_* helpers instead of inline handler " + name)
  }
  if lower is ("href" | "src" | "action" | "formaction" | "xlink:href") &&
    is_script_url(value) {
    Attribute(lower, "#blocked")
  } else {
    Attribute(lower, value)
  }
}

///|
/// A boolean attribute: present when `on` is true, absent otherwise.
pub fn[Msg] flag(name : String, on : Bool) -> Attr[Msg] {
  if on {
    attr(name, "")
  } else {
    Nothing
  }
}

///|
/// Identifies a child among its siblings, so that reordering a list moves DOM
/// nodes (keeping focus and scroll) instead of rewriting them.
pub fn[Msg] key(k : String) -> Attr[Msg] {
  Key(k)
}

///|
pub fn[Msg] id(v : String) -> Attr[Msg] {
  attr("id", v)
}

///|
pub fn[Msg] class(v : String) -> Attr[Msg] {
  attr("class", v)
}

///|
pub fn[Msg] name(v : String) -> Attr[Msg] {
  attr("name", v)
}

///|
pub fn[Msg] type_(v : String) -> Attr[Msg] {
  attr("type", v)
}

///|
pub fn[Msg] placeholder(v : String) -> Attr[Msg] {
  attr("placeholder", v)
}

///|
pub fn[Msg] href(v : String) -> Attr[Msg] {
  attr("href", v)
}

///|
/// The value of an input or textarea, controlled by the server.
pub fn[Msg] value(v : String) -> Attr[Msg] {
  attr("value", v)
}

///|
pub fn[Msg] checked(on : Bool) -> Attr[Msg] {
  flag("checked", on)
}

///|
pub fn[Msg] disabled(on : Bool) -> Attr[Msg] {
  flag("disabled", on)
}

///|
pub fn[Msg] on_click(msg : Msg) -> Attr[Msg] {
  On("click", Fixed(msg))
}

///|
pub fn[Msg] on_input(f : (String) -> Msg) -> Attr[Msg] {
  On("input", WithValue(f))
}

///|
/// For checkboxes the value is `"true"` or `"false"`.
pub fn[Msg] on_change(f : (String) -> Msg) -> Attr[Msg] {
  On("change", WithValue(f))
}

///|
/// Receives the key name, for example `"Enter"`.
pub fn[Msg] on_keydown(f : (String) -> Msg) -> Attr[Msg] {
  On("keydown", WithValue(f))
}

///|
/// Receives the form fields by `name`. The browser's own submit is prevented.
pub fn[Msg] on_submit(f : (Map[String, String]) -> Msg) -> Attr[Msg] {
  On("submit", WithForm(f))
}

///|
fn is_name(s : String) -> Bool {
  guard !s.is_empty() else { return false }
  for c in s {
    guard c is ('a'..<='z' | 'A'..<='Z' | '0'..<='9' | '-' | '_' | ':') else {
      return false
    }
  }
  true
}

///|
/// Browsers ignore control characters and whitespace inside the scheme, so
/// they are ignored here too.
fn is_script_url(value : String) -> Bool {
  let b = StringBuilder()
  for c in value {
    if c > ' ' {
      b.write_char(c)
    }
  }
  let s = b.to_string().to_lower()
  s.has_prefix("javascript:") || s.has_prefix("vbscript:")
}
