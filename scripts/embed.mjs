// Embeds client/ratatosk.js in the server package as a MoonBit string.
// `--check` only verifies that the embedded copy is current.
import { readFileSync, writeFileSync } from "node:fs";
const root = new URL("..", import.meta.url);
const js = readFileSync(new URL("client/ratatosk.js", root), "utf8");
const out =
  "// Generated from client/ratatosk.js by `just embed`. Do not edit.\n\n///|\n" +
  "let client_js : String =\n" +
  js.trimEnd().split("\n").map((l) => "  #|" + l + "\n").join("");
const target = new URL("server/client_js.mbt", root);
if (process.argv.includes("--check")) {
  if (readFileSync(target, "utf8") !== out) {
    console.error("server/client_js.mbt is stale: run `just embed`");
    process.exit(1);
  }
} else writeFileSync(target, out);
