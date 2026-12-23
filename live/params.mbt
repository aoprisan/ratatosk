///|
/// What `init` knows about the request that opened a session.
///
/// All of it comes from the client, so check it before trusting it: look up a
/// session cookie, for example, rather than believing a user name in one.
pub struct Params {
  /// Path parameters by name, decoded: `/users/:id` gives `"id"`.
  path : Map[String, String]
  /// Query parameters, decoded. The first value wins if a name is repeated.
  query : Map[String, String]
  cookies : Map[String, String]
  /// Headers, with names in lower case.
  headers : Map[String, String]
}

///|
/// Everything is empty by default, so tests name only what they need.
pub fn Params::Params(
  path~ : Map[String, String] = Map([]),
  query~ : Map[String, String] = Map([]),
  cookies~ : Map[String, String] = Map([]),
  headers~ : Map[String, String] = Map([]),
) -> Params {
  { path, query, cookies, headers, }
}
