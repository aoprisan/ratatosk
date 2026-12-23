///|
/// In-process publish/subscribe between live sessions, and from the rest of
/// your server to them.
pub struct Hub {
  priv topics : Map[String, Map[Int32, (String) -> Unit]]
  priv mut next_id : Int32
}

///|
pub fn Hub::Hub() -> Hub {
  { topics: Map([]), next_id: 0 }
}

///|
/// Delivers a payload to every session subscribed to the topic.
pub fn Hub::publish(self : Hub, topic : String, payload : String) -> Unit {
  guard self.topics.get(topic) is Some(subscribers) else { return }
  // Copied, because a subscriber may leave while we are delivering.
  for deliver in subscribers.values().collect() {
    deliver(payload)
  }
}

///|
fn Hub::subscribe(
  self : Hub,
  topic : String,
  deliver : (String) -> Unit,
) -> Int32 {
  let id = self.next_id
  self.next_id += 1
  let subscribers = match self.topics.get(topic) {
    Some(s) => s
    None => {
      let s : Map[Int32, (String) -> Unit] = Map([])
      self.topics[topic] = s
      s
    }
  }
  subscribers[id] = deliver
  id
}

///|
fn Hub::unsubscribe(self : Hub, topic : String, id : Int32) -> Unit {
  guard self.topics.get(topic) is Some(subscribers) else { return }
  subscribers.remove(id)
  if subscribers.is_empty() {
    self.topics.remove(topic)
  }
}
