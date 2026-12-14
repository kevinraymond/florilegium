// The same options give the same SVG: twice in a row, and again after other pages were grown
// (no state leaks from one page into the next). No Lua, no browser.
//   node test/page_determinism.js [quick]
"use strict";
const page = require("../src/page.js");
const { cases } = require("./cases.js");

const cs = cases(process.argv[2] === "quick");
const first = cs.map((o) => page.page(o).svg);
let bad = 0;
cs.forEach((o, i) => {
  const again = page.page(o).svg;
  if (again !== first[i] || page.page(o).svg !== again) { bad++; console.log("NOT DETERMINISTIC", JSON.stringify(o)); }
  if (!/^<svg[^]*<\/svg>\n$/.test(again) || /NaN|undefined|Infinity/.test(again)) { bad++; console.log("MALFORMED", JSON.stringify(o)); }
});
console.log(`pages ${cs.length}, failures ${bad}`);
process.exit(bad ? 1 : 0);
