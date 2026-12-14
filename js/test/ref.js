// The reference Lua for the cross-checks: the repository's own *.lua, as they are.
// Numbers are compared with a tolerance (near), since JS and Lua take sin, pow, log... from
// different math libraries, which may differ in the last bit.
"use strict";
const path = require("path");

const LUA = process.env.LUA || "texlua";
const root = path.resolve(__dirname, "../..");
const refdir = () => root;

// two lines agree when they have the same tokens, numbers within a tolerance: 16 hex digits
// (a double's bits, as the cases print them) to 1e-9 relative, a decimal to one unit in its
// last place (a rounding tie may go either way); SVG elements, see nearSvg
const HEX = /^[0-9a-f]{16}$/, DEC = /^-?\d+(\.(\d+))?$/;
const buf = new DataView(new ArrayBuffer(8));
const unhex = (s) => { for (let i = 0; i < 8; i++) buf.setUint8(i, parseInt(s.slice(2 * i, 2 * i + 2), 16)); return buf.getFloat64(0); };
function nearTok(a, b) {
  if (a === b) return true;
  const sa = a.split(","), sb = b.split(",");
  if (sa.length > 1 || sb.length > 1) return sa.length === sb.length && sa.every((x, i) => nearTok(x, sb[i]));
  if (HEX.test(a) && HEX.test(b)) {
    const x = unhex(a), y = unhex(b);
    return Math.abs(x - y) <= 1e-9 * Math.max(1, Math.abs(x), Math.abs(y));
  }
  const ma = DEC.exec(a), mb = DEC.exec(b);
  if (ma && mb) {
    const d = Math.max((ma[2] || "").length, (mb[2] || "").length);
    return Math.abs(Number(a) - Number(b)) <= 1.000001 * Math.pow(10, -d);
  }
  return false;
}
// SVG: the same text once every number is masked, and each number within one unit of its last
// digit (a point rounded to the other tenth moves the two relative numbers around it by one)
const NUM = /-?\d*\.?\d+/g;
function nearSvg(a, b) {
  const sk = (s) => s.replace(NUM, " # ").replace(/ +/g, " ");
  if (sk(a) !== sk(b)) return false;
  const na = a.match(NUM) || [], nb = b.match(NUM) || [];
  return na.every((x, i) => nearTok(x, nb[i]));
}
function near(a, b) {
  if (a === b) return true;
  if (a === undefined || b === undefined) return false;
  const ta = a.split(/\s+/), tb = b.split(/\s+/);
  if (ta.length === tb.length && ta.every((x, i) => nearTok(x, tb[i]))) return true;
  return a.includes("<") && nearSvg(a, b);
}

module.exports = { LUA, refdir, near };
