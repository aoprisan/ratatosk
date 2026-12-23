///|
test "path parameters are decoded" {
  assert_true(percent_decode("Od%C3%ADn%2fa+b") == "Odín/a+b")
  assert_true(percent_decode("100%") == "100%")
  assert_true(percent_decode("%zz%4") == "%zz%4")
}

///|
test "the script is always loaded from this site" {
  assert_true(base_of("/") == "/_rt")
  assert_true(base_of("/users/42/") == "/users/42/_rt")
  assert_true(base_of("//evil.example/x") == "/evil.example/x/_rt")
  assert_true(base_of("/\\evil.example") == "/evil.example/_rt")
}
