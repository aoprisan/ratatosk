// Browser tests for the example servers.
//   node run.mjs counter|chat|pages [base-url]
import assert from "node:assert/strict";
import { chromium } from "playwright-core";

const which = process.argv[2];
const base = process.argv[3] ?? "http://127.0.0.1:3000/";
const browser = await chromium.launch({
  executablePath: process.env.CHROMIUM || undefined,
  channel: process.env.CHROMIUM ? undefined : "chrome",
});

async function open(path = "", cookies = []) {
  const context = await browser.newContext();
  await context.addCookies(cookies.map((c) => ({ ...c, url: base })));
  const page = await context.newPage();
  page.on("pageerror", (e) => { throw e; });
  // Keep a handle on the socket, so that a test can cut the connection.
  await page.addInitScript(() => {
    const Real = window.WebSocket;
    window.WebSocket = class extends Real {
      constructor(url) { super(url); window.__ws = this; }
      // Lets a test pretend that the server has dropped the session.
      send(data) { super.send(window.__forget ? data.replace(/"k":"\w+"/, '"k":null') : data); }
    };
  });
  await page.goto(new URL(path, base).href);
  await live(page);
  return page;
}
const live = (page) => page.waitForSelector('#rt-root[data-rt-state="live"]');
const text = (page, sel, want) =>
  page.waitForFunction(([s, w]) => document.querySelector(s)?.textContent === w, [sel, want], { timeout: 5000 });

const suites = {
  counter: {
    async "clicks update the page"() {
      const page = await open();
      for (let i = 0; i < 20; i++) await page.click("#inc");
      await page.click("#dec");
      await text(page, "#count", " 19 ");
    },
    async "fast typing is never overwritten"() {
      const page = await open();
      const name = "Ratatosk <the squirrel> & friends";
      await page.locator("#name").pressSequentially(name);
      await text(page, "h1", "Hello, " + name);
      assert.equal(await page.inputValue("#name"), name);
      assert.equal(await page.evaluate(() => document.activeElement.id), "name");
    },
    async "a dropped connection resumes the session"() {
      const page = await open();
      await page.click("#inc");
      await text(page, "#count", " 1 ");
      await page.evaluate(() => window.__ws.close());
      await page.waitForSelector('#rt-root[data-rt-state="offline"]');
      await live(page);
      await text(page, "#count", " 1 ");
      await page.click("#inc");
      await text(page, "#count", " 2 ");
    },
    async "reconnecting takes over a connection the server still thinks is open"() {
      const page = await open();
      await page.click("#inc");
      await text(page, "#count", " 1 ");
      // As when the network changes: the page sees its socket close, but the
      // server does not. So run the client's close handler and leave it open.
      await page.evaluate(() => { window.__old = window.__ws; window.__old.onclose(); });
      await page.waitForSelector('#rt-root[data-rt-state="offline"]');
      await live(page);
      await text(page, "#count", " 1 ");
      await page.waitForFunction(() => window.__old.readyState === 3, null, { timeout: 5000 });
      await page.click("#inc");
      await text(page, "#count", " 2 ");
      // The connection that lost the session must not have disturbed it.
      await page.evaluate(() => window.__ws.close());
      await page.waitForSelector('#rt-root[data-rt-state="offline"]');
      await live(page);
      await text(page, "#count", " 2 ");
    },
    async "the live session gets the parameters of the page"() {
      const page = await open('hello/Od%C3%ADn%20"%3Cb%3E?a="%3E%26&count=5');
      await text(page, "h1", 'Hello, Odín "<b>');
      await text(page, "#count", " 5 ");
      await page.click("#inc");
      await text(page, "#count", " 6 ");
    },
    async "cookies reach the live session"() {
      const page = await open("", [{ name: "name", value: "Freya", httpOnly: true }]);
      await text(page, "h1", "Hello, Freya");
    },
    async "a doubled slash does not load the script from another site"() {
      const html = await (await fetch(new URL(base).origin + "//hello/x")).text();
      assert.match(html, /<script src="\/hello\/x\/_rt\/client\.js">/);
    },
    async "sessions are separate"() {
      const [a, b] = [await open(), await open()];
      await a.click("#inc");
      await text(a, "#count", " 1 ");
      await text(b, "#count", " 0 ");
    },
    async "bad frames close the socket"() {
      const page = await open();
      const code = await page.evaluate(() => new Promise((done) => {
        window.__ws.addEventListener("close", (e) => done(e.code));
        window.__ws.send("garbage");
      }));
      assert.equal(code, 1008);
    },
  },
  chat: {
    async "messages reach everyone and clear the draft"() {
      const [a, b] = [await open(), await open()];
      await a.fill('[name="nick"]', "Huginn");
      await a.fill("#body", "hello");
      await a.press("#body", "Enter");
      await text(b, "#lines li:last-child", "Huginn: hello");
      await text(a, "#lines li:last-child", "Huginn: hello");
      await a.waitForFunction(() => document.querySelector("#body").value === "");
    },
    async "reordering moves nodes instead of recreating them"() {
      const page = await open();
      for (const word of ["one", "two", "three"]) {
        await page.fill("#body", word);
        await page.press("#body", "Enter");
        await text(page, "#lines li:last-child", "anon: " + word);
      }
      await page.evaluate(() => { document.querySelector("#lines li").marked = true; });
      await page.click("#newest");
      await text(page, "#lines li:first-child", "anon: three");
      assert.equal(await page.evaluate(() => document.querySelector("#lines li:last-child").marked), true);
    },
    async "timers tick without disturbing typing"() {
      const page = await open();
      await page.locator("#body").pressSequentially("slow and steady", { delay: 150 });
      assert.equal(await page.inputValue("#body"), "slow and steady");
      assert.notEqual(await page.textContent("#uptime"), "Connected for 0 s");
    },
  },
};

suites.pages = {
  async "links, back and forward change the page without reloading"() {
    const page = await open("item/1");
    await page.evaluate(() => { window.marked = true; });
    for (const n of [2, 3]) {
      await page.click("#next");
      await text(page, "h1", "Item " + n);
      assert.equal(new URL(page.url()).pathname, "/item/" + n);
    }
    await page.goBack();
    await text(page, "h1", "Item 2");
    await page.goForward();
    await text(page, "h1", "Item 3");
    await text(page, "#moves", "4 moves");
    assert.equal(await page.evaluate(() => window.marked), true);
    await page.reload();
    await live(page);
    await text(page, "h1", "Item 3");
    await text(page, "#moves", "0 moves");
  },
  async "going back while offline is caught up on"() {
    const page = await open("item/1");
    await page.click("#next");
    await text(page, "h1", "Item 2");
    await page.evaluate(() => new Promise((done) => {
      window.addEventListener("popstate", done);
      window.__ws.onclose();
      history.back();
    }));
    await text(page, "h1", "Item 1");
    await text(page, "#moves", "2 moves");
  },
  async "a new session starts at the current address"() {
    const page = await open("item/1");
    await page.click("#next");
    await text(page, "#moves", "1 moves");
    await page.evaluate(() => { window.__forget = true; window.__ws.close(); });
    await text(page, "#moves", "0 moves");
    await text(page, "h1", "Item 2");
  },
  async "other addresses are loaded as new pages"() {
    const page = await open("item/4");
    for (const [button, path, title] of [["#reload", "/item/5", "Item 5"], ["#home", "/", "Item 1"]]) {
      await page.evaluate(() => { window.marked = true; });
      await page.click(button);
      await page.waitForURL(new URL(path, base).href);
      await live(page);
      await text(page, "h1", title);
      assert.equal(await page.evaluate(() => window.marked), undefined);
    }
  },
  async "ctrl-click opens a new tab"() {
    const page = await open("item/1");
    const [tab] = await Promise.all([
      page.context().waitForEvent("page"),
      page.click("#next", { modifiers: ["Control"] }),
    ]);
    await text(tab, "h1", "Item 2");
    await text(page, "h1", "Item 1");
    assert.equal(new URL(page.url()).pathname, "/item/1");
  },
};

let failed = 0;
for (const [name, run] of Object.entries(suites[which])) {
  try {
    await run();
    console.log("ok   " + name);
  } catch (err) {
    failed += 1;
    console.log("FAIL " + name + "\n" + err.stack);
  }
}
await browser.close();
process.exit(failed ? 1 : 0);
