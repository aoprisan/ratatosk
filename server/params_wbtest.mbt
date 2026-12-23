///|
test "path parameters are decoded" {
  assert_true(percent_decode("Od%C3%ADn%2fa+b") == "Odín/a+b")
  assert_true(percent_decode("100%") == "100%")
  assert_true(percent_decode("%zz%4") == "%zz%4")
}

///|
test "queries are parsed" {
  let query = parse_query("a=1&&b=x+y%2B%3D&a=2&c&d==")
  assert_true(query == Map([("a", "1"), ("b", "x y+="), ("c", ""), ("d", "=")]))
}

///|
test "paths match like in the router" {
  assert_true(match_path("/", "/") == Some(Map([])))
  assert_true(
    match_path("/item/:id", "//item/a%20b/") == Some(Map([("id", "a b")])),
  )
  assert_true(match_path("/item/:id", "/item") is None)
  assert_true(match_path("/item/:id", "/item/1/2") is None)
  assert_true(match_path("/item/:id", "/other/1") is None)
}

///|
test "the script is always loaded from this site" {
  assert_true(base_of("/") == "/_rt")
  assert_true(base_of("/users/42/") == "/users/42/_rt")
  assert_true(base_of("//evil.example/x") == "/evil.example/x/_rt")
  assert_true(base_of("/\\evil.example") == "/evil.example/_rt")
}

///|
test "only safe URLs are followed" {
  let to = (url : String) => target_of("/item/:id", url)
  for url in ["/item/2", "/item/2?a=b#c", "?a=b"] {
    guard to(url) is Inside else { fail(url) }
  }
  for url in ["/", "/item", "https://example.com/", "HTTP://example.com"] {
    guard to(url) is Outside else { fail(url) }
  }
  for
    url in [
      "", "item/2", "//evil.example", "/\\evil.example", "/\t/evil.example", "javascript:alert(1)",
      " javascript:alert(1)", "java\nscript:alert(1)", "data:text/html,x",
    ] {
    guard to(url) is Refused else { fail(url) }
  }
}
