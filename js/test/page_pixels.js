// The port's pages against the repo's Lua, as pictures (the SVG text may differ: the math
// libraries differ in the last bit and the Lua's SVG format may change). Both are rendered in
// Chromium (Playwright) at 600 px wide; a page passes when nothing is painted inside its text
// block and the painted share of the page is within 30% of the Lua's.
//   node test/page_pixels.js [quick]      (LUA=lua5.4 if there is no texlua)
"use strict";
const { LUA, refdir } = require("./ref.js");
const fs = require("fs");
const os = require("os");
const path = require("path");
const { execFileSync } = require("child_process");
const { chromium } = require("playwright");
const page = require("../src/page.js");
const { cases } = require("./cases.js");

const W = 600;

(async () => {
  const cs = cases(process.argv[2] === "quick");
  const tmp = fs.mkdtempSync(path.join(os.tmpdir(), "pagepx-"));
  const browser = await chromium.launch();
  const tab = await browser.newPage();
  await tab.goto("about:blank");
  // ink: the painted share of the sheet; text: the painted share of the text block (cm from
  // the paper's lower left, mirror undone; the SVG may carry a bleed on every side).
  // Counted in the page, so that the pixels need not travel.
  const stats = (svg, m) => tab.evaluate(async ({ url, W, m }) => {
    const img = new Image();
    img.src = url;
    await img.decode();
    const H = Math.round(W * img.naturalHeight / img.naturalWidth);
    const c = document.createElement("canvas");
    c.width = W; c.height = H;
    const x = c.getContext("2d");
    x.fillStyle = "#fff"; x.fillRect(0, 0, W, H);
    x.drawImage(img, 0, 0, W, H);
    const d = x.getImageData(0, 0, W, H).data;
    const [x0, y0, x1, y1] = m.text, b = m.bleed;
    const sx = W / (m.pw + 2 * b), sy = H / (m.ph + 2 * b);
    const tx0 = Math.ceil((x0 + b) * sx), tx1 = Math.floor((x1 + b) * sx);
    const ty0 = Math.ceil((m.ph - y1 + b) * sy), ty1 = Math.floor((m.ph - y0 + b) * sy);
    let ink = 0, text = 0, tn = 0;
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      const i = 4 * (y * W + x), on = 255 * 3 - (d[i] + d[i + 1] + d[i + 2]) > 30;
      if (on) ink++;
      if (x >= tx0 && x < tx1 && y >= ty0 && y < ty1) { tn++; if (on) text++; }
    }
    return { ink: ink / (W * H), text: tn ? text / tn : 0 };
  }, { url: "data:image/svg+xml;base64," + Buffer.from(svg).toString("base64"), W, m });
  const pct = (v) => (100 * v).toFixed(2).padStart(7) + "%";
  let bad = 0;
  console.log("page", " ".repeat(54), "ink lua", " ink js", "text lua", "text js");
  for (const o of cs) {
    const r = page.page(o), g = r.g;
    let x0 = g.textleft, x1 = g.textright;
    if (g.mirror) { x0 = g.pw - g.textright; x1 = g.pw - g.textleft; }
    const meta = { pw: g.pw, ph: g.ph, text: [x0, o.textend ? g.spilly : g.ybot, x1, g.ytop], bleed: g.bleed || 0 };
    const args = [path.join(__dirname, "../lua/ref_page.lua"), refdir(), path.join(tmp, "r.svg")];
    for (const [k, v] of Object.entries(o)) args.push(k + "=" + v);
    const name = ("seed " + o.seed + " " + o.paper + (g.mirror ? " mirror" : "") + (o.textend ? " end " + o.textend : "") +
      ["season", "density", "intensity", "visitors", "ink", "bleed"].filter((k) => o[k] !== undefined).map((k) => " " + k + " " + o[k]).join("")).padEnd(58);
    let lua;
    try { execFileSync(LUA, args, { stdio: ["ignore", "ignore", "pipe"] }); lua = fs.readFileSync(path.join(tmp, "r.svg"), "utf8"); }
    catch (e) { bad++; console.log(name, "FAIL: Lua:", String(e.stderr || e).split("\n")[0]); continue; }
    const sl = await stats(lua, meta), sj = await stats(r.svg, meta);
    const why = [];
    if (sj.text > Math.max(0.002, sl.text * 1.5)) why.push("paint in the text block");
    if (Math.abs(sj.ink - sl.ink) > 0.3 * sl.ink) why.push("ink differs by more than 30%");
    if (why.length) bad++;
    console.log(name, pct(sl.ink), pct(sj.ink), pct(sl.text), pct(sj.text), why.length ? "FAIL: " + why.join(", ") : "ok");
  }
  await browser.close();
  fs.rmSync(tmp, { recursive: true, force: true });
  console.log(`pages ${cs.length}, failures ${bad}`);
  process.exit(bad ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(2); });
