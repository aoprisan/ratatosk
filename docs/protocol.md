# Wire protocol

JSON text frames on `{path}/_rt/ws`. `client/ratatosk.js` and `live/protocol.mbt`
must agree with this file.

`{path}` is the real path of the page, and the socket URL repeats the page's
query string, so that both requests carry the same parameters.

## Client to server

| Frame | Meaning |
| ----- | ------- |
| `{"t":"hello","k":token\|null}` | First frame. The token resumes a session. |
| `{"t":"e","r":rev,"s":seq,"p":[0,2],"e":"click","v":value}` | An event at a path in revision `r`. `v` is absent, a string, or an object of form fields. |
| `{"t":"hb"}` | Heartbeat, every 20 s. The server gives up after 60 s of silence. |

`seq` starts at 1 on every connection.

A token belongs to one connection at a time. If the old connection still looks
open to the server, the new one takes the session over and the old is closed.

## Server to client

| Frame | Meaning |
| ----- | ------- |
| `{"t":"m","r":rev,"k":token,"h":html}` | Mount: replace the whole page. |
| `{"t":"p","r":rev,"a":ack,"p":[patches]}` | Patches. `ack` is the last event processed. |

Every event gets a `p` frame, even with no patches.

## Patches

Paths are `childNodes` indices from the single root node. Patches apply in order.

| Patch | Meaning |
| ----- | ------- |
| `["r",path,html]` | Replace the node |
| `["t",path,text]` | Set a text node |
| `["a",path,name,value]` | Set an attribute |
| `["d",path,name]` | Remove an attribute |
| `["c",path,[2,"<li>…</li>",0]]` | New child list: a number keeps that old child, a string creates one |

## Rules that keep it correct

1. Virtual and real child positions must match. `html.node` merges adjacent text
   and drops empty text for this reason.
2. The server keeps the last 32 rendered trees and resolves an event in the tree
   for its `r`. Older events are acknowledged and ignored.
3. The client skips a `value` patch if the user typed in that field after the
   event being acknowledged.
