// Generated from client/ratatosk.js by `just embed`. Do not edit.

///|
let client_js : String =
  #|// ratatosk browser client. No build step, no dependencies.
  #|// Edit this file, then run `just embed` to refresh server/client_js.mbt.
  #|(function (window) {
  #|  "use strict";
  #|  var document = window.document;
  #|  var root = document.getElementById("rt-root");
  #|  if (!root) return;
  #|
  #|  var ws = null; // the open connection, or null
  #|  var ready = false; // true once the first mount frame has arrived
  #|  var token = null; // resumes the session after a dropped connection
  #|  var rev = 0; // revision of the view on screen
  #|  var seq = 0; // number of the last event sent
  #|  var retries = 0;
  #|  var pending = new WeakMap(); // input element -> seq of its last input event
  #|  var shown = here(); // path and query the server knows about
  #|  var composing = false; // true while an IME composition is open
  #|
  #|  // ---- DOM patches -------------------------------------------------------
  #|
  #|  function parse(html, parent) {
  #|    // Parse in the parent's context, so that <tr>, <li> or <option> survive.
  #|    var box = parent.cloneNode(false);
  #|    box.innerHTML = html;
  #|    return box.firstChild || document.createTextNode("");
  #|  }
  #|
  #|  function find(path) {
  #|    var node = root.firstChild;
  #|    for (var i = 0; i < path.length; i++) node = node.childNodes[path[i]];
  #|    return node;
  #|  }
  #|
  #|  function setAttr(el, name, value, ack) {
  #|    el.setAttribute(name, value);
  #|    if (name === "value" && "value" in el) {
  #|      // Do not overwrite text typed after the event this patch answers.
  #|      if ((pending.get(el) || 0) <= ack && el.value !== value) el.value = value;
  #|    } else if (name === "checked") el.checked = true;
  #|    else if (name === "selected") el.selected = true;
  #|  }
  #|
  #|  function removeAttr(el, name) {
  #|    el.removeAttribute(name);
  #|    if (name === "checked") el.checked = false;
  #|    else if (name === "selected") el.selected = false;
  #|  }
  #|
  #|  function setChildren(el, plan) {
  #|    var old = Array.prototype.slice.call(el.childNodes);
  #|    var next = plan.map(function (step) {
  #|      return typeof step === "number" ? old[step] : parse(step, el);
  #|    });
  #|    var keep = new Set(next);
  #|    old.forEach(function (n) {
  #|      if (!keep.has(n)) el.removeChild(n);
  #|    });
  #|    // Moving a node drops its focus, so the focused child stays put and the
  #|    // others are placed around it.
  #|    var active = document.activeElement;
  #|    var pivot = next.findIndex(function (n) {
  #|      return n === active || (n.contains && n.contains(active));
  #|    });
  #|    if (pivot >= 0 && next[pivot].parentNode === el) {
  #|      for (var i = 0; i < pivot; i++) el.insertBefore(next[i], next[pivot]);
  #|      for (var j = next.length - 1; j > pivot; j--) {
  #|        var after = next[j + 1] || null;
  #|        if (next[j].parentNode !== el || next[j].nextSibling !== after)
  #|          el.insertBefore(next[j], after);
  #|      }
  #|      return;
  #|    }
  #|    var cursor = el.firstChild;
  #|    next.forEach(function (n) {
  #|      if (n === cursor) cursor = cursor.nextSibling;
  #|      else el.insertBefore(n, cursor);
  #|    });
  #|  }
  #|
  #|  function apply(patch, ack) {
  #|    var node = find(patch[1]);
  #|    switch (patch[0]) {
  #|      case "r":
  #|        node.parentNode.replaceChild(parse(patch[2], node.parentNode), node);
  #|        break;
  #|      case "t":
  #|        node.data = patch[2];
  #|        break;
  #|      case "a":
  #|        setAttr(node, patch[2], patch[3], ack);
  #|        break;
  #|      case "d":
  #|        removeAttr(node, patch[2]);
  #|        break;
  #|      case "c":
  #|        setChildren(node, patch[2]);
  #|        break;
  #|    }
  #|  }
  #|
  #|  // ---- Events ------------------------------------------------------------
  #|
  #|  function pathTo(node) {
  #|    var path = [];
  #|    for (; node.parentNode !== root; node = node.parentNode)
  #|      path.unshift(Array.prototype.indexOf.call(node.parentNode.childNodes, node));
  #|    return path;
  #|  }
  #|
  #|  function handlerFor(node, type) {
  #|    for (; node && node !== root; node = node.parentNode) {
  #|      var names = node.getAttribute && node.getAttribute("data-rt");
  #|      if (names && names.split(" ").indexOf(type) >= 0) return node;
  #|    }
  #|    return null;
  #|  }
  #|
  #|  function payload(el, event) {
  #|    if (event.type === "keydown") return event.key;
  #|    if (event.type === "submit") {
  #|      var fields = {};
  #|      new window.FormData(el).forEach(function (v, k) {
  #|        if (typeof v === "string") fields[k] = v; // files are not supported
  #|      });
  #|      return fields;
  #|    }
  #|    if (event.type === "input" || event.type === "change")
  #|      return el.type === "checkbox" ? String(el.checked) : String(el.value);
  #|    return undefined;
  #|  }
  #|
  #|  function onEvent(event) {
  #|    if (event.type === "input" && (composing || event.isComposing)) return;
  #|    var el = handlerFor(event.target, event.type);
  #|    if (!el) return;
  #|    // Ctrl-click and the like open a link in a new tab, without our help.
  #|    if (event.type === "click" && event.target.closest("a[href]") &&
  #|        (event.ctrlKey || event.metaKey || event.shiftKey || event.altKey)) return;
  #|    // Even when offline, a live form must not navigate away.
  #|    if (event.type === "submit") event.preventDefault();
  #|    if (event.type === "click" && event.target.closest("a")) event.preventDefault();
  #|    if (!ready) return;
  #|    seq += 1;
  #|    if (event.type === "input") pending.set(el, seq);
  #|    send({ t: "e", r: rev, s: seq, p: pathTo(el), e: event.type, v: payload(el, event) });
  #|  }
  #|
  #|  ["click", "input", "change", "keydown", "submit"].forEach(function (type) {
  #|    root.addEventListener(type, onEvent);
  #|  });
  #|  root.addEventListener("compositionstart", function () {
  #|    composing = true;
  #|  });
  #|  root.addEventListener("compositionend", function (event) {
  #|    composing = false;
  #|    onEvent({ type: "input", target: event.target });
  #|  });
  #|
  #|  // ---- Address -----------------------------------------------------------
  #|
  #|  function here() {
  #|    return window.location.pathname + window.location.search;
  #|  }
  #|
  #|  // Reports the address if it changed. While offline nothing is lost: this runs
  #|  // again after the next mount.
  #|  function moved() {
  #|    if (!ready || here() === shown) return;
  #|    shown = here();
  #|    seq += 1;
  #|    send({ t: "n", s: seq, u: shown });
  #|  }
  #|
  #|  function push(url) {
  #|    var target = new URL(url, window.location.href).href;
  #|    if (target !== window.location.href) window.history.pushState(null, "", target);
  #|    moved();
  #|  }
  #|
  #|  window.addEventListener("popstate", moved);
  #|
  #|  // ---- Connection --------------------------------------------------------
  #|
  #|  function send(frame) {
  #|    if (ws && ws.readyState === 1) ws.send(JSON.stringify(frame));
  #|  }
  #|
  #|  function receive(event) {
  #|    var frame = JSON.parse(event.data);
  #|    if (frame.t === "m") {
  #|      token = frame.k;
  #|      rev = frame.r;
  #|      seq = 0;
  #|      pending = new WeakMap();
  #|      retries = 0;
  #|      root.innerHTML = frame.h;
  #|      ready = true;
  #|      root.setAttribute("data-rt-state", "live");
  #|      moved();
  #|    } else if (frame.t === "p") {
  #|      try {
  #|        frame.p.forEach(function (patch) {
  #|          apply(patch, frame.a);
  #|        });
  #|        rev = frame.r;
  #|      } catch (err) {
  #|        // The page no longer matches the server (a browser extension, say).
  #|        // Reconnecting resumes the session and mounts it afresh.
  #|        console.error("ratatosk: resyncing", err);
  #|        ws.close();
  #|      }
  #|    } else if (frame.t === "u") push(frame.u);
  #|    else if (frame.t === "l") window.location.assign(frame.u);
  #|  }
  #|
  #|  function connect() {
  #|    var url = new URL(root.getAttribute("data-rt-ws"), window.location.href);
  #|    url.protocol = url.protocol === "https:" ? "wss:" : "ws:";
  #|    var socket = new window.WebSocket(url.href);
  #|    ws = socket;
  #|    socket.onopen = function () {
  #|      shown = here();
  #|      send({ t: "hello", k: token, u: shown });
  #|    };
  #|    socket.onmessage = receive;
  #|    socket.onclose = function () {
  #|      if (ws !== socket) return;
  #|      ws = null;
  #|      ready = false;
  #|      root.setAttribute("data-rt-state", "offline");
  #|      var delay = Math.min(10000, 250 * Math.pow(2, retries++));
  #|      window.setTimeout(connect, delay * (0.5 + Math.random() / 2));
  #|    };
  #|  }
  #|
  #|  window.setInterval(function () {
  #|    send({ t: "hb" });
  #|  }, 20000);
  #|  connect();
  #|})(window);
