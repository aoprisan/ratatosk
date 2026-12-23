///|
/// The JSON the browser client understands. See docs/protocol.md.
pub fn[Msg] Patch::encode(self : Patch[Msg]) -> Json {
  match self {
    Replace(p, h) => ["r", path_json(p), Json::string(h.render())]
    SetText(p, s) => ["t", path_json(p), Json::string(s)]
    SetAttr(p, k, v) => ["a", path_json(p), Json::string(k), Json::string(v)]
    RemoveAttr(p, k) => ["d", path_json(p), Json::string(k)]
    Children(p, plan) =>
      [
        "c",
        path_json(p),
        Json::array(
          plan.map(step => {
            match step {
              Keep(i) => Json::number(i.to_double())
              Insert(h) => Json::string(h.render())
            }
          }),
        ),
      ]
  }
}

///|
fn path_json(path : Array[Int32]) -> Json {
  Json::array(path.map(i => Json::number(i.to_double())))
}
