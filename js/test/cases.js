// The pages the page tests grow: e-reader shapes, mirror, seasons, density, colors, bleed.
"use strict";
const BASE = { paper: "120x200", left: "36mm", right: "12mm", top: "36mm", bottom: "12mm", headsep: "0mm", headheight: "0pt", textend: "50mm" };
const SHAPES = [
  { paper: "70x150", left: "22mm", right: "6mm", top: "20mm", bottom: "8mm" },
  { paper: "90x160", left: "28mm", right: "8mm", top: "24mm", bottom: "10mm", textend: "40mm" },
  { paper: "150x200", left: "48mm", right: "14mm", top: "30mm", bottom: "14mm", textend: "60mm" },
  { paper: "200x150", left: "60mm", right: "16mm", top: "24mm", bottom: "12mm", textend: "35mm" },
  { paper: "120x200", left: "12mm", right: "36mm", top: "36mm", bottom: "12mm", textend: "50mm" },
  { paper: "105.5x187.3", left: "33.3mm", right: "11mm", top: "30.25mm", bottom: "9.7mm", textend: "47.5mm" },
];
const EXTRAS = [{}, { season: "spring" }, { season: "autumn" }, { season: "0.7" }, { density: "0.5" }, { density: "0.2" },
  { visitors: false }, { intensity: "0.6" }, { ink: "5B2A1F", accent: "2F66B4" }];

function cases(quick) {
  const out = [1, 2, 6, 8].map((seed) => Object.assign({}, BASE, { seed }));
  if (!quick) {
    let k = 0;
    for (const seed of [3, 11, 42, 777]) for (const sh of SHAPES)
      out.push(Object.assign({ headsep: "0mm", headheight: "0pt" }, sh, { seed }, EXTRAS[k++ % EXTRAS.length]));
  }
  out.push(Object.assign({}, BASE, { seed: 3, bleed: "14mm" }));
  out.push(Object.assign({}, BASE, { seed: 7, bleed: "14mm", left: "12mm", right: "36mm" }));
  return out;
}

module.exports = { cases };
