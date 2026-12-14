// ink.js — a port of florilegium-ink.lua (florilegium, Kevin Raymond, MIT): the drawing core.
// Copyright (c) 2026 Kevin Raymond; JavaScript port (c) 2026 jfoboss. MIT License: see LICENSE.
// Geometry is computed here; the output is SVG elements as strings, as Lua's SVG backend
// writes them (test/ink_cross.js compares them; the built-in math may differ from Lua's in the last bit).
// Points are [x, y] arrays; point lists are plain 0-indexed arrays.
"use strict";
const { sin, cos, pow } = Math;
const sqrt = Math.sqrt, floor = Math.floor, abs = Math.abs;
const pi = Math.PI;
const rad = pi / 180;
const CM = 72 / 2.54;
const M = {};
M.CM = CM;
// "%.Nf" as Lua prints it, "-0.0" for minus zero included (exact ties may round the other way)
const fixed = (x, n) => (x === 0 && 1 / x < 0 ? "-" : "") + x.toFixed(n);
M.fixed = fixed;

// ---------------------------------------------------------------- random
// mulberry32: the step runs in JS 32-bit arithmetic (Math.imul, >>> 0),
// the same as Lua's 64-bit integers masked with 0xffffffff.
function rng(seed) {
  let s = floor(seed) >>> 0;
  const r = {};
  r.u = function () {
    s = (s + 0x6D2B79F5) >>> 0;
    let t = s;
    t = Math.imul(t ^ (t >>> 15), t | 1) >>> 0;
    t = (t ^ ((t + (Math.imul(t ^ (t >>> 7), t | 61) >>> 0)) >>> 0)) >>> 0;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
  r.range = (a, b) => a + (b - a) * r.u();
  r.sym = (a) => a * (2 * r.u() - 1);
  r.int = (a, b) => a + floor((b - a + 1) * r.u());
  r.chance = (p) => r.u() < p;
  r.pick = (t) => t[floor(t.length * r.u())];          // Lua: t[1 + floor(#t * u)]
  r.normal = () => { const u1 = Math.max(r.u(), 1e-12); return sqrt(-2 * Math.log(u1)) * cos(2 * pi * r.u()); };
  r.fork = () => rng(floor(r.u() * 4294967295));
  r.save = () => s;
  r.load = (v) => { s = v; };
  return r;
}
M.rng = rng;

// ---------------------------------------------------------------- noise
M.noise1 = function (rg) {
  const g = new Array(256);
  for (let i = 0; i <= 255; i++) g[i] = rg.sym(1);
  return function (x) {
    const i = floor(x); const f = x - i;
    const a = g[i & 255] * f, b = g[(i + 1) & 255] * (f - 1);
    const u = f * f * (3 - 2 * f);
    return 2 * (a + (b - a) * u);
  };
};
M.fbm1 = function (rg, oct) {
  const ns = [];
  for (let k = 1; k <= oct; k++) ns[k] = M.noise1(rg);
  return function (x) {
    let v = 0, a = 1, f = 1;
    for (let k = 1; k <= oct; k++) { v = v + a * ns[k](x * f + 17 * k); a = a * 0.5; f = f * 2; }
    return v;
  };
};

// ---------------------------------------------------------------- color
const srgb_dec = (c) => c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4);
const srgb_enc = (c) => c <= 0.0031308 ? 12.92 * c : 1.055 * pow(c, 1 / 2.4) - 0.055;
const cbrt = (x) => x < 0 ? -(pow(-x, 1 / 3)) : pow(x, 1 / 3);

function rgb_to_oklch(r, g, b) {
  r = srgb_dec(r); g = srgb_dec(g); b = srgb_dec(b);
  const l = cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
  const m = cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
  const s = cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
  const L = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s;
  const A = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s;
  const B = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s;
  return [L, sqrt(A * A + B * B), Math.atan2(B, A) / rad];
}
function oklch_to_rgb(L, C, h) {
  const A = C * cos(h * rad), B = C * sin(h * rad);
  const l = pow(L + 0.3963377774 * A + 0.2158037573 * B, 3);
  const m = pow(L - 0.1055613458 * A - 0.0638541728 * B, 3);
  const s = pow(L - 0.0894841775 * A - 1.2914855480 * B, 3);
  const r = 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s;
  const g = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s;
  const b = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s;
  if (r < -1e-4 || g < -1e-4 || b < -1e-4 || r > 1.0001 || g > 1.0001 || b > 1.0001) return null;
  const c = (x) => srgb_enc(Math.min(1, Math.max(0, x)));
  return [c(r), c(g), c(b)];
}
function oklch_clamped(L, C, h) {
  const v = oklch_to_rgb(L, C, h);
  if (v) return v;
  let lo = 0, hi = C;
  for (let k = 1; k <= 18; k++) { const mid = (lo + hi) / 2; if (oklch_to_rgb(L, mid, h)) lo = mid; else hi = mid; }
  return oklch_to_rgb(L, lo, h);
}

const STOPS = [
  [0.00, 0.25, 0.105, 6],
  [0.18, 0.35, 0.150, 3],
  [0.38, 0.47, 0.175, 0],
  [0.58, 0.60, 0.145, -3],
  [0.80, 0.77, 0.080, -6],
  [1.00, 0.92, 0.030, -8],
];
const REF_C = 0.175;
let ramp = [];
let hue = 263, chroma_k = 1;
let lift = 0, pale = 0;

function build_ramp() {
  for (let i = 0; i <= 100; i++) {
    const t = i / 100;
    let k = 0;
    while (STOPS[k + 1][0] < t) k++;
    const a = STOPS[k], b = STOPS[k + 1];
    const u = (t - a[0]) / (b[0] - a[0]);
    const L = a[1] + (b[1] - a[1]) * u;
    const C = (a[2] + (b[2] - a[2]) * u) * chroma_k;
    const h = hue + a[3] + (b[3] - a[3]) * u;
    ramp[i] = oklch_clamped(L, C, h);
  }
}
M.set_ink = function (r, g, b) {
  const [, C, h] = rgb_to_oklch(r, g, b);
  hue = h; chroma_k = Math.max(0.15, Math.min(1.3, C / REF_C));
  build_ramp();
};
M.set_ink(0x24 / 255, 0x56 / 255, 0xC4 / 255);

let accent = [0.71, 0.40, 0.18];
M.set_accent = (r, g, b) => { accent = [r, g, b]; };

M.tone = function (t) {
  t = t + (1 - t) * lift;
  if (pale > 0) t = t + (1 - t) * pale;
  const i = Math.max(0, Math.min(100, floor(t * 100 + 0.5)));
  return ramp[i];
};
const toward_white = (c, v) => [c[0] + (1 - c[0]) * v, c[1] + (1 - c[1]) * v, c[2] + (1 - c[2]) * v];
M.accent = function (k) {
  if (k === undefined || k === null) k = 0;
  let c;
  if (k >= 0) c = toward_white(accent, k);
  else c = [accent[0] * (1 + k), accent[1] * (1 + k), accent[2] * (1 + k)];
  if (pale > 0) c = toward_white(c, pale);
  return c;
};
let accent_ramp = null, accent_key = null;
M.in_accent = function (fn) {
  const key = `${fixed(accent[0], 3)} ${fixed(accent[1], 3)} ${fixed(accent[2], 3)}`;
  const main = ramp;
  if (accent_key !== key) {
    const h0 = hue, c0 = chroma_k;
    const [, C, h] = rgb_to_oklch(accent[0], accent[1], accent[2]);
    ramp = []; hue = h; chroma_k = Math.max(0.15, Math.min(1.3, C / REF_C));
    build_ramp();
    accent_ramp = ramp; accent_key = key; hue = h0; chroma_k = c0;
  }
  ramp = accent_ramp;
  fn();
  ramp = main;
};
M.white = [1, 1, 1];
M.paper = [0.995, 0.993, 0.985];
M.set_lift = (v) => { const old = lift; lift = v; return old; };
M.get_lift = () => lift;
M.set_pale = (v) => { const old = pale; pale = v; return old; };

// ---------------------------------------------------------------- transforms
let T = [CM, 0, 0, CM, 0, 0];
let stack = [];
M.set_transform = (t) => { T = t; };
M.page_transform = (mirror) => (mirror !== undefined && mirror !== null && mirror !== false)
  ? [-CM, 0, 0, CM, mirror * CM, 0] : [CM, 0, 0, CM, 0, 0];
M.get_transform = () => T;
M.push = () => { stack.push(T); };
M.pop = () => { T = stack.pop(); };
M.translate = (x, y) => { T = [T[0], T[1], T[2], T[3], T[0] * x + T[2] * y + T[4], T[1] * x + T[3] * y + T[5]]; };
M.rotate = function (deg) {
  const c = cos(deg * rad), s = sin(deg * rad);
  T = [T[0] * c + T[2] * s, T[1] * c + T[3] * s, -T[0] * s + T[2] * c, -T[1] * s + T[3] * c, T[4], T[5]];
};
M.scale = (sx, sy) => { if (sy === undefined || sy === null) sy = sx; T = [T[0] * sx, T[1] * sx, T[2] * sy, T[3] * sy, T[4], T[5]]; };
M.unit = () => sqrt(abs(T[0] * T[3] - T[1] * T[2])) / CM;
M.to_page = (x, y) => [(T[0] * x + T[2] * y + T[4]) / CM, (T[1] * x + T[3] * y + T[5]) / CM];

// ---------------------------------------------------------------- output
let layers = new Map(), cur = 5;
let tags = new Map(), tag = null, recording = false;
function put(s) {
  let b = layers.get(cur);
  if (!b) { b = []; layers.set(cur, b); tags.set(cur, []); }
  b.push(s);
  if (recording) tags.get(cur)[b.length - 1] = tag;
}
M.layer = (n) => { const old = cur; cur = n; return old; };
M.tag = (t) => { const old = tag; tag = t; return old; };
M.record = (on) => { recording = on; tag = null; };

// ---------------------------------------------------------------- SVG output
// As florilegium-ink.lua's SVG backend writes it (florilegium-svg.lua): coordinates in page bp,
// y up, but in tenths of a bp, as integers (the SVG's root group scales by 0.1 and flips), and a
// path in relative commands (m l c s z, a repeated command left implicit): each point is rounded
// on its own and the next is written as the difference of the rounded integers, so no error adds
// up. Each fill or stroke is a <path> whose paint is a class (svg_style() writes the classes), a
// clip a <clipPath> and a group that unclip() closes (or else the end of the literal); clip ids
// count literals and clips from svg_begin(prefix).
let path = [];
let px = 0, py = 0, sx = 0, sy = 0, cmd = null;   // the current point and subpath start (tenths), last command
function reset() { path = []; px = 0; py = 0; sx = 0; sy = 0; cmd = null; }
// two numbers; a minus sign separates them by itself, and none is needed right after a letter
function d2(dx, dy, first) {
  if (first || dx < 0) return dy < 0 ? dx + "" + dy : dx + " " + dy;
  return dy < 0 ? " " + dx + dy : " " + dx + " " + dy;
}
const hexCache = new WeakMap();
function hex3(c) {
  let s = hexCache.get(c);
  if (s) return s;
  const h = (v) => Math.max(0, Math.min(255, floor(Number(fixed(v, 3)) * 255 + 0.5)));
  const r = h(c[0]), g = h(c[1]), b = h(c[2]);
  if (r % 17 === 0 && g % 17 === 0 && b % 17 === 0) s = "#" + (r / 17).toString(16) + (g / 17).toString(16) + (b / 17).toString(16);
  else s = "#" + [r, g, b].map((v) => (v < 16 ? "0" : "") + v.toString(16)).join("");
  hexCache.set(c, s);
  return s;
}
// the opacity in percent as the PDF graphics state rounds it: undefined for opaque
const opac = (op) => { op = floor((op === undefined || op === null ? 1 : op) * 100 + 0.5); return op >= 100 ? undefined : op; };
// "%.2f" without trailing zeros or a leading zero: 0.5 -> ".5", 3 -> "3"
const short = (v) => v.toFixed(2).replace(/0+$/, "").replace(/\.$/, "").replace(/^0\./, ".");
// paint as classes: one per distinct fill or stroke (color, opacity, width, dash, multiply), named
// a..z, aa.. in order of first use
let classes = new Map(), classNames = [], classRules = [];
function classOf(key, rule) {
  let n = classRules.length, name = "";
  do { name = String.fromCharCode(97 + n % 26) + name; n = floor(n / 26) - 1; } while (n >= 0);
  classes.set(key, name);
  classNames.push(name); classRules.push(rule);
  return name;
}
// clips: ids are `prefix`, the number of the literal and "c" and the number of the clip in it
let svgId = "", svgLit = 0, svgNclip = 0, svgOpen = 0;
// start a document: forget the classes, count literals and clips from 1 again
M.svg_begin = (prefix) => {
  classes = new Map(); classNames = []; classRules = [];
  svgId = prefix || ""; svgLit = 0; svgNclip = 0; svgOpen = 0;
};
// the classes used since svg_begin as CSS, each selector under `scope` (the root group's id)
M.svg_style = (scope) => classNames.map((n, i) => scope + " ." + n + "{" + classRules[i] + "}").join("");

// a point -> integer tenths of a bp on the page
const RX = (x, y) => floor((T[0] * x + T[2] * y + T[4]) * 10 + 0.5);
const RY = (x, y) => floor((T[1] * x + T[3] * y + T[5]) * 10 + 0.5);
M.moveto = (x, y) => {
  const X = RX(x, y), Y = RY(x, y);
  path.push("m" + d2(X - px, Y - py, true));
  px = X; py = Y; sx = X; sy = Y; cmd = "l";                  // numbers after a moveto are lineto
};
M.lineto = (x, y) => {
  const X = RX(x, y), Y = RY(x, y);
  if (cmd === "l") path.push(d2(X - px, Y - py));
  else { path.push("l" + d2(X - px, Y - py, true)); cmd = "l"; }
  px = X; py = Y;
};
M.curveto = (x1, y1, x2, y2, x3, y3) => {
  const X1 = RX(x1, y1), Y1 = RY(x1, y1), X2 = RX(x2, y2), Y2 = RY(x2, y2), X3 = RX(x3, y3), Y3 = RY(x3, y3);
  let s;
  if (cmd === "c") s = d2(X1 - px, Y1 - py); else { s = "c" + d2(X1 - px, Y1 - py, true); cmd = "c"; }
  path.push(s + d2(X2 - px, Y2 - py) + d2(X3 - px, Y3 - py));
  px = X3; py = Y3;
};
M.close = () => { path.push("z"); px = sx; py = sy; cmd = null; };
M.poly = function (pts, closed) {
  M.moveto(pts[0][0], pts[0][1]);
  for (let i = 1; i < pts.length; i++) M.lineto(pts[i][0], pts[i][1]);
  if (closed) M.close();
};
// where the first control point is the reflection of the last one through the joint, "s" leaves
// it out, if the reflected rounded points land within 0.1 bp of it
M.smooth = function (pts, closed, tension) {
  const n = pts.length;
  if (n < 3) return M.poly(pts, closed);
  const k = (tension === undefined || tension === null ? 1 : tension) / 6;
  const at = (i) => closed ? pts[(((i - 1) % n) + n) % n] : pts[Math.max(1, Math.min(n, i)) - 1];   // i is a Lua index
  M.moveto(pts[0][0], pts[0][1]);
  const last = closed ? n : n - 1;
  const a = T[0] * 10, b = T[1] * 10, c = T[2] * 10, d = T[3] * 10, e = T[4] * 10 + 0.5, f = T[5] * 10 + 0.5;
  let qx = null, qy = null;                                   // the last second control point (tenths)
  for (let i = 1; i <= last; i++) {
    const p0 = at(i - 1), p1 = at(i), p2 = at(i + 1), p3 = at(i + 2);
    const x1 = p1[0] + (p2[0] - p0[0]) * k, y1 = p1[1] + (p2[1] - p0[1]) * k;
    const x2 = p2[0] - (p3[0] - p1[0]) * k, y2 = p2[1] - (p3[1] - p1[1]) * k;
    const X2 = floor(a * x2 + c * y2 + e), Y2 = floor(b * x2 + d * y2 + f);
    const X3 = floor(a * p2[0] + c * p2[1] + e), Y3 = floor(b * p2[0] + d * p2[1] + f);
    let s;
    if (qx !== null && abs(2 * px - qx - (a * x1 + c * y1 + e - 0.5)) <= 1 && abs(2 * py - qy - (b * x1 + d * y1 + f - 0.5)) <= 1) {
      if (cmd === "s") s = d2(X2 - px, Y2 - py); else { s = "s" + d2(X2 - px, Y2 - py, true); cmd = "s"; }
    } else {
      const X1 = floor(a * x1 + c * y1 + e), Y1 = floor(b * x1 + d * y1 + f);
      if (cmd === "c") s = d2(X1 - px, Y1 - py); else { s = "c" + d2(X1 - px, Y1 - py, true); cmd = "c"; }
      s += d2(X2 - px, Y2 - py);
    }
    path.push(s + d2(X3 - px, Y3 - py));
    px = X3; py = Y3; qx = X2; qy = Y2;
  }
  if (closed) M.close();
};
M.circle = function (x, y, r) {
  const k = 0.5523 * r;
  M.moveto(x + r, y);
  M.curveto(x + r, y + k, x + k, y + r, x, y + r);
  M.curveto(x - k, y + r, x - r, y + k, x - r, y);
  M.curveto(x - r, y - k, x - k, y - r, x, y - r);
  M.curveto(x + k, y - r, x + r, y - k, x + r, y);
  M.close();
};
function take() { const s = path.join(""); reset(); return s; }

M.fill = function (c, op, mult) {
  const o = opac(op), col = hex3(c);
  const key = col + "/" + (o === undefined ? "" : o) + (mult ? "m" : "");
  const cl = classes.get(key) || classOf(key, "fill:" + col + (o !== undefined ? ";fill-opacity:" + short(o / 100) : "") +
    (mult ? ";mix-blend-mode:multiply" : ""));
  put('<path class="' + cl + '" d="' + take() + '"/>');
};
M.stroke = function (c, w, op, mult, dash) {
  const o = opac(op);
  let da;
  if (dash) {                                  // "[2 2] 0" -> "20 20" (tenths)
    const a = /\[(.*?)\]/.exec(dash)[1].split(/\s+/).filter((v) => v !== "").map((v) => short(Number(v) * 10));
    if (a.length > 0) da = a.join(" ");
  }
  const col = hex3(c), ws = short(floor(w * 100 + 0.5) / 10);
  const key = col + "/" + ws + "/" + (da || "") + "/" + (o === undefined ? "" : o) + (mult ? "m" : "");
  const cl = classes.get(key) || classOf(key, "fill:none;stroke:" + col + ";stroke-width:" + ws +
    (da ? ";stroke-dasharray:" + da : "") + (o !== undefined ? ";stroke-opacity:" + short(o / 100) : "") +
    (mult ? ";mix-blend-mode:multiply" : ""));
  put('<path class="' + cl + '" d="' + take() + '"/>');
};
M.clip = () => {
  svgNclip++; svgOpen++;
  const id = svgId + (svgLit + 1) + "c" + svgNclip;
  put('<clipPath id="' + id + '"><path d="' + take() + '"/></clipPath><g clip-path="url(#' + id + ')">');
};
M.unclip = () => { svgOpen--; put("</g>"); };
M.discard = () => { reset(); };
M.flood = function (c, x0, y0, x1, y1) {
  M.poly([[x0, y0], [x1, y0], [x1, y1], [x0, y1]], true);
  M.fill(c);
};

// Output: Lua writes a literal into a TeX node; here it goes to the sink(s)
let sink = null;
M.set_sink = (fn) => { sink = fn; };
function literal(parts) {
  if (parts.length === 0) return 0;
  const s = parts.join("\n") + "\n</g>".repeat(svgOpen);      // a literal closes the clip groups left open in it
  svgLit++; svgNclip = 0; svgOpen = 0;
  if (sink) sink(s);
  return s.length;
}
const sorted_keys = () => Array.from(layers.keys()).sort((a, b) => a - b);
M.flush = function () {
  const parts = [];
  for (const k of sorted_keys()) parts.push(layers.get(k).join("\n"));
  layers = new Map(); tags = new Map();
  return literal(parts);
};
M.take_recording = function () {
  const rec = { keys: sorted_keys(), layers, tags };
  layers = new Map(); tags = new Map(); recording = false; tag = null;
  return rec;
};
M.emit = function (rec, keep) {
  const parts = [];
  for (const k of rec.keys) {
    const L = rec.layers.get(k), Tg = rec.tags.get(k), out = [];
    for (let i = 0; i < L.length; i++) {
      const t = Tg[i];
      if (t === undefined || t === null || keep(t)) out.push(L[i]);
    }
    if (out.length > 0) parts.push(out.join("\n"));
  }
  return literal(parts);
};

// ---------------------------------------------------------------- geometry
function normals(pts) {
  const n = pts.length, out = new Array(n);
  for (let i = 0; i < n; i++) {
    const a = pts[Math.max(0, i - 1)], b = pts[Math.min(n - 1, i + 1)];
    const dx = b[0] - a[0], dy = b[1] - a[1];
    let L = sqrt(dx * dx + dy * dy);
    if (L < 1e-9) L = 1;
    out[i] = [-dy / L, dx / L];
  }
  return out;
}
M.normals = normals;

// Lua: local s, L = ink.arclen(pts). Here: s (s[i] is the length up to point i, s[0] = 0),
// the total length is s.total, so a call inside an argument list, where Lua keeps
// only the first value, works too.
M.arclen = function (pts) {
  const s = [0];
  let acc = 0;
  for (let i = 1; i < pts.length; i++) {
    acc = acc + sqrt(pow(pts[i][0] - pts[i - 1][0], 2) + pow(pts[i][1] - pts[i - 1][1], 2));
    s[i] = acc;
  }
  s.total = acc;
  return s;
};

M.ribbon = function (pts, width) {
  const nrm = normals(pts);
  const s = M.arclen(pts), L = s.total;
  const left = [], right = [];
  for (let i = 0; i < pts.length; i++) {
    const p = pts[i];
    const w = width(L > 0 ? s[i] / L : 0) / 2;
    left.push([p[0] + nrm[i][0] * w, p[1] + nrm[i][1] * w]);
    right.push([p[0] - nrm[i][0] * w, p[1] - nrm[i][1] * w]);
  }
  const out = left;
  for (let i = right.length - 1; i >= 0; i--) out.push(right[i]);
  return out;
};

M.taper = function (x0, y0, x1, y1, x2, y2, x3, y3, w0, w1) {
  const nrm = (dx, dy) => { const L = sqrt(dx * dx + dy * dy); if (L < 1e-9) return [0, 0]; return [-dy / L, dx / L]; };
  const [n0x, n0y] = nrm(x1 - x0, y1 - y0);
  const [n1x, n1y] = nrm(x2 - x0, y2 - y0);
  const [n2x, n2y] = nrm(x3 - x1, y3 - y1);
  const [n3x, n3y] = nrm(x3 - x2, y3 - y2);
  const h0 = w0 / 2, h1 = (2 * w0 + w1) / 6, h2 = (w0 + 2 * w1) / 6, h3 = w1 / 2;
  M.moveto(x0 + n0x * h0, y0 + n0y * h0);
  M.curveto(x1 + n1x * h1, y1 + n1y * h1, x2 + n2x * h2, y2 + n2y * h2, x3 + n3x * h3, y3 + n3y * h3);
  M.lineto(x3 - n3x * h3, y3 - n3y * h3);
  M.curveto(x2 - n2x * h2, y2 - n2y * h2, x1 - n1x * h1, y1 - n1y * h1, x0 - n0x * h0, y0 - n0y * h0);
  M.close();
};

M.catmull = function (pts, per) {
  const out = [], n = pts.length;
  for (let i = 1; i <= n - 1; i++) {                      // i is a Lua index
    const p0 = pts[Math.max(i - 1, 1) - 1], p1 = pts[i - 1], p2 = pts[i], p3 = pts[Math.min(i + 2, n) - 1];
    for (let k = 0; k <= per - 1; k++) {
      const t = k / per; const t2 = t * t, t3 = t * t * t;
      const c = (j) => 0.5 * (2 * p1[j] + (-p0[j] + p2[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t2 + (-p0[j] + 3 * p1[j] - 3 * p2[j] + p3[j]) * t3);
      out.push([c(0), c(1)]);
    }
  }
  out.push([pts[n - 1][0], pts[n - 1][1]]);
  return out;
};

M.sample = function (f, n, v0, v1) {
  if (v0 === undefined || v0 === null) v0 = 0;
  if (v1 === undefined || v1 === null) v1 = 1;
  const out = [];
  for (let i = 0; i <= n; i++) { const p = f(v0 + (v1 - v0) * i / n); out.push([p[0], p[1]]); }   // like { x, y } in Lua: a new point
  return out;
};

M.bezier3 = function (x0, y0, x1, y1, x2, y2, x3, y3) {
  return function (v) {
    const u = 1 - v;
    const a = u * u * u, b = 3 * u * u * v, c = 3 * u * v * v, d = v * v * v;
    return [a * x0 + b * x1 + c * x2 + d * x3, a * y0 + b * y1 + c * y2 + d * y3];
  };
};

// Lua: local out, c, nrm = ink.blade(...). Here: out, with c and nrm as properties out.c, out.nrm
M.blade = function (spine, n, wl, wr, edge) {
  const c = M.sample(spine, n);
  const nrm = normals(c);
  const left = [], right = [];
  for (let i = 0; i <= n; i++) {
    const v = i / n;
    let el = 0, er = 0;
    if (edge) { el = edge(v, 1); er = edge(v, -1); }
    let a = wl(v) + el, b = wr(v) + er;
    if (a < 0) a = 0;
    if (b < 0) b = 0;
    left[i] = [c[i][0] + nrm[i][0] * a, c[i][1] + nrm[i][1] * a];
    right[i] = [c[i][0] - nrm[i][0] * b, c[i][1] - nrm[i][1] * b];
  }
  const out = [];
  for (let i = 0; i <= n; i++) out.push(left[i]);
  for (let i = n - 1; i >= 1; i--) out.push(right[i]);
  out.c = c; out.nrm = nrm;
  return out;
};

M.blob = function (rg, x, y, rx, ry, rough, n) {
  if (n === undefined || n === null) n = 9;
  const ph = rg.range(0, 2 * pi), ph2 = rg.range(0, 2 * pi), rot = rg.range(0, 2 * pi);
  const out = [];
  for (let i = 0; i <= n - 1; i++) {
    const a = 2 * pi * i / n;
    const k = 1 + rough * (0.6 * sin(2 * a + ph) + 0.4 * sin(3 * a + ph2)) + rough * 0.5 * rg.sym(1);
    const px = rx * k * cos(a), py = ry * k * sin(a);
    out.push([x + px * cos(rot) - py * sin(rot), y + px * sin(rot) + py * cos(rot)]);
  }
  return out;
};

module.exports = M;
