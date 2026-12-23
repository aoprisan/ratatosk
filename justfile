default: check test

# Refresh the embedded copy of the browser client
embed:
    node scripts/embed.mjs

check:
    node scripts/embed.mjs --check
    moon check --deny-warn

test:
    moon test

fmt:
    moon fmt

counter:
    moon run examples/counter/main

chat:
    moon run examples/chat/main

pages:
    moon run examples/pages/main

# Browser tests: builds each example, runs it on port 3000, drives it with Chrome
e2e:
    npm --prefix e2e install --silent
    just _e2e counter
    just _e2e chat
    just _e2e pages

_e2e name:
    #!/usr/bin/env bash
    set -euo pipefail
    moon build examples/{{name}}/main
    moon run examples/{{name}}/main & server=$!
    trap 'pkill -P $server 2>/dev/null; kill $server 2>/dev/null || true' EXIT
    curl -s -o /dev/null --retry 40 --retry-delay 1 --retry-connrefused http://127.0.0.1:3000/
    node e2e/run.mjs {{name}}
