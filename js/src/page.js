// page.js — a port of the needed parts of florilegium-svg.lua and florilegium.lua (florilegium, Kevin Raymond, MIT):
// Copyright (c) 2026 Kevin Raymond; JavaScript port (c) 2026 jfoboss. MIT License: see LICENSE.
// TeX-style lengths, colors as xcolor gives them, page layout, garden, SVG.
// Only the flora theme, default summer, no header (head=false), no author page.
"use strict";
const ink = require("./ink.js");
const grow = require("./grow.js");
const fixed = ink.fixed;

const floor = Math.floor;
const idiv = (a, b) => floor(a / b);          // Lua integer // for non-negatives
const imod = (a, b) => a - floor(a / b) * b;

// ---------------------------------------------------------------- lengths (TeX scan_dimen)
const UNITS = { pt: [1, 1], mm: [7227, 2540], cm: [7227, 254], in: [7227, 100], bp: [7227, 7200] };
function sp(s) {
  s = String(s);
  const m = s.match(/^\s*([-+]?)(\d*)\.?(\d*)\s*([A-Za-z]*)\s*$/);
  if (!m || m[2] + m[3] === "") throw new Error("florilegium: not a length: '" + s + "'");
  const [, sign, int, frac, unit] = m;
  const u = UNITS[unit === "" ? "mm" : unit];
  if (!u) throw new Error("florilegium: unknown unit '" + unit + "' in '" + s + "'");
  let v = int !== "" ? parseInt(int, 10) : 0, f = 0;
  if (frac !== "") {
    let a = 0;
    for (let k = Math.min(frac.length, 17); k >= 1; k--) a = idiv(a + Number(frac[k - 1]) * 131072, 10);
    f = idiv(a + 1, 2);
  }
  if (u[0] !== 1) {
    const q = idiv(v * u[0], u[1]), r = imod(v * u[0], u[1]);
    f = idiv(u[0] * f + 65536 * r, u[1]);
    v = q + idiv(f, 65536);
    f = imod(f, 65536);
  }
  const n = v * 65536 + f;
  return sign === "-" ? -n : n;
}

// ---------------------------------------------------------------- colors as in xcolor
function print_scaled(s) {
  const out = [String(idiv(s, 65536)), "."];
  let delta = 10;
  s = 10 * imod(s, 65536) + 5;
  do {
    if (delta > 65536) s = s + 0x8000 - 50000;
    out.push(String(idiv(s, 65536)));
    s = 10 * imod(s, 65536); delta = delta * 10;
  } while (!(s <= delta));
  return out.join("");
}
function xcolor(n) {
  const q = idiv(n, 255); let r = imod(n, 255); const digits = [];
  for (let k = 1; k <= 6; k++) { r = r * 10; digits.push(idiv(r, 255)); r = imod(r, 255); }
  let s = sp(q + "." + digits.slice(0, 5).join("") + "pt");
  if (digits[5] > 4) s = s + 1;
  return Number(print_scaled(s).replace(/\.0$/, ""));
}
function html(h) {
  h = String(h).replace(/^#/, "");
  if (!/^[0-9a-fA-F]{6}$/.test(h)) throw new Error("florilegium: not a color (RRGGBB): '" + h + "'");
  return [xcolor(parseInt(h.slice(0, 2), 16)), xcolor(parseInt(h.slice(2, 4), 16)), xcolor(parseInt(h.slice(4, 6), 16))];
}

// ---------------------------------------------------------------- layout (florilegium.geometry)
const SP_CM = 2.54 / (72.27 * 65536);
function geometry(dimen) {
  const inch = 2.54;
  const cm = (name) => dimen[name] * SP_CM;
  const g = { pw: cm("paperwidth"), ph: cm("paperheight"), textleft: inch + 0 * SP_CM + cm("oddsidemargin") };
  g.textright = g.textleft + cm("textwidth");
  if (g.pw - g.textright > g.textleft + 0.05) {
    g.mirror = true;
    const tl = g.textleft; g.textleft = g.pw - g.textright; g.textright = g.pw - tl;
  }
  g.ytop = g.ph - inch - cm("topmargin") - cm("headheight") - cm("headsep");
  g.ybot = g.ytop - cm("textheight");
  g.colright = g.textleft - 0.4;
  g.headrule = g.ytop + cm("headsep") - 0.1;
  g.footy = g.ybot - cm("footskip");
  return g;
}

const DEFAULTS = { paper: [ "210mm", "297mm" ], left: "68mm", right: "22mm", top: "32mm", bottom: "30mm",
  headsep: "8mm", headheight: "12pt", footskip: "30pt" };

// o: seed (integer ≥ 1), paper [w, h] (lengths) or "WxH" in mm, left right top bottom headsep headheight
// footskip, textend, season, density, intensity, visitors, ink, accent, background, id.
// Returns { svg, g, stats }.
function page(o) {
  o = Object.assign({}, o || {});
  for (const k of Object.keys(DEFAULTS)) if (o[k] === undefined || o[k] === null) o[k] = DEFAULTS[k];
  let paper = o.paper;
  if (typeof paper === "string") {
    const m = /^(\d+\.?\d*)x(\d+\.?\d*)$/.exec(paper);
    if (!m) throw new Error("florilegium: unknown paper '" + paper + "'");
    paper = [m[1] + "mm", m[2] + "mm"];
  }
  const pg = 1;
  const pw = sp(paper[0]), ph = sp(paper[1]);
  const L = sp(o.left), R = sp(o.right), T = sp(o.top), B = sp(o.bottom);
  const hh = sp(o.headheight), hs = sp(o.headsep), inch = sp("1in");
  const tw = pw - L - R, th = ph - T - B;
  if (tw <= 0 || th <= 0) throw new Error("florilegium: the margins leave no room for the text");
  const dimen = { paperwidth: pw, paperheight: ph, textwidth: tw, textheight: th,
    oddsidemargin: L - inch, topmargin: T - inch - hh - hs, headheight: hh, headsep: hs, footskip: sp(o.footskip) };

  const streams = [];
  ink.set_sink((s) => streams.push(s));
  const id = o.id || ("flo" + floor(Number(o.seed) || 0) + "-");
  ink.svg_begin(id);
  const [ir, ig, ib] = html(o.ink || "2456C4");
  const [ar, ag, ab] = html(o.accent || "B4662F");
  ink.set_ink(ir, ig, ib); ink.set_accent(ar, ag, ab);
  const fx = Number(o.seed);
  if (!(fx >= 1)) throw new Error("florilegium: a seed is a positive integer");
  const seed = floor(fx) * 7919 + pg * 131;
  let age = o.season;
  if (age === undefined || age === null || age === "summer") age = undefined;
  else if (age === "spring") age = 0;
  else if (age === "autumn") age = 1;
  else { age = Number(age); if (Number.isNaN(age)) throw new Error("florilegium: a season is spring, summer, autumn or 0..1"); }
  const density = o.density !== undefined && o.density !== null && !Number.isNaN(Number(o.density)) ? Number(o.density) : 1;
  const intensity = o.intensity !== undefined && o.intensity !== null && !Number.isNaN(Number(o.intensity)) ? Number(o.intensity) : 1;
  const visitors = o.visitors !== false;

  const g = geometry(dimen);
  let spill = 0, spilly = 0;
  if (o.textend !== undefined && o.textend !== null) { spill = 1; spilly = g.ytop - sp(o.textend) * 2.54 / (72.27 * 65536); }
  g.marks = [];
  g.seed = seed; g.spill = spill; g.spilly = spilly; g.visitors = visitors; g.age = age; g.theme = undefined;
  if (density < 1) g.density = Math.max(0.03, density);
  // bleed (a length, florilegium-svg.lua's --bleed): the garden runs that far past the
  // paper's edges, uncut, and the SVG grows by as much on every side
  const bleed = o.bleed !== undefined && o.bleed !== null ? sp(o.bleed) * 2.54 / (72.27 * 65536) : undefined;
  if (bleed !== undefined) g.bleed = bleed;
  const old = ink.set_pale(0.85 * (1 - Math.max(0, Math.min(1, intensity))));
  let stats;
  try {
    stats = grow.page(g).stats;
  } catch (e) {
    ink.take_recording(); ink.discard(); ink.set_lift(0); ink.set_pale(0);
    throw e;
  } finally {
    ink.set_pale(old);
    ink.set_sink(null);
  }
  ink.set_pale(0);

  const CM = 72 / 2.54;
  const W = g.pw * CM, H = g.ph * CM;
  const out = [bleed === undefined
    ? '<svg xmlns="http://www.w3.org/2000/svg" width="' + fixed(g.pw * 10, 2) + 'mm" height="' + fixed(g.ph * 10, 2) +
      'mm" viewBox="0 0 ' + fixed(W, 2) + " " + fixed(H, 2) + '">'
    : '<svg xmlns="http://www.w3.org/2000/svg" width="' + fixed((g.pw + 2 * bleed) * 10, 2) + 'mm" height="' +
      fixed((g.ph + 2 * bleed) * 10, 2) + 'mm" viewBox="' + fixed(-bleed * CM, 2) + " " + fixed(-bleed * CM, 2) + " " +
      fixed(W + 2 * bleed * CM, 2) + " " + fixed(H + 2 * bleed * CM, 2) + '">'];
  if (o.background) {
    const h = String(o.background).replace(/^#/, "");
    if (!/^[0-9a-fA-F]{6}$/.test(h)) throw new Error("florilegium: not a color (RRGGBB): '" + h + "'");
    out.push('<rect width="' + fixed(W, 2) + '" height="' + fixed(H, 2) + '" fill="#' + h.toLowerCase() + '"/>');
  }
  root(out, id, H, streams);
  return { svg: out.join("\n"), g, stats };
}

// ink's elements under the root group: paths in tenths of a bp (scaled by 0.1, y flipped), paint
// in classes, whose rules go into a <style> scoped to the group's id, so that several gardens
// can share one HTML page
function root(out, id, H, streams) {
  out.push("<style>" + ink.svg_style("#" + id + "g") + "</style>");
  out.push('<g id="' + id + 'g" transform="matrix(.1 0 0 -.1 0 ' + fixed(H, 2) + ')" stroke-linecap="round" stroke-linejoin="round">');
  for (const s of streams) if (s !== "") out.push(s);
  out.push("</g></svg>\n");
}

module.exports = { page, sp, xcolor, html, root, geometry };
