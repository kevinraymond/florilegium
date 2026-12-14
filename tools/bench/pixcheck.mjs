// Compare two sets of pages written by tools/bench/bench.lua, as pictures:
//   node tools/bench/pixcheck.mjs BASEDIR NEWDIR [--strict]
// Renders every NAME.svg of both in Chromium (Playwright) at 600 px wide and reports, per page:
//   ink     the share of the paper that is painted (any pixel visibly off white)
//   text    the share of the text block that is painted: must stay ~0 in both
//   diff    the share of pixels that differ visibly between the two
// Without --strict the layout may change (another rng, another algorithm): a page passes when
// nothing is painted in its text block and its ink stays within 30% of the base's. With
// --strict it must also look the same: diff under 0.5%.
// Copyright (c) 2026 Kevin Raymond. MIT License: see LICENSE or florilegium.sty.
import { createRequire } from 'node:module'
import fs from 'node:fs'
import path from 'node:path'

// Playwright through require, so a global install (NODE_PATH) is found too
const { chromium } = createRequire(import.meta.url)('playwright')

const [baseDir, newDir, flag] = process.argv.slice(2)
const strict = flag === '--strict'
if (!baseDir || !newDir) { console.error('usage: node tools/bench/pixcheck.mjs BASEDIR NEWDIR [--strict]'); process.exit(2) }
const W = 600
const names = fs.readdirSync(baseDir).filter((f) => f.endsWith('.svg')).map((f) => f.slice(0, -4)).sort()

const browser = await chromium.launch()
const page = await browser.newPage()
await page.goto('about:blank')

// rasterize one SVG (as a data URL, so no file access is needed) and return its RGBA pixels
async function pixels(file) {
  const svg = fs.readFileSync(file)
  const url = 'data:image/svg+xml;base64,' + svg.toString('base64')
  return page.evaluate(async ({ url, W }) => {
    const img = new Image()
    img.src = url
    await img.decode()
    const H = Math.round(W * img.naturalHeight / img.naturalWidth)
    const c = document.createElement('canvas')
    c.width = W; c.height = H
    const x = c.getContext('2d')
    x.fillStyle = '#fff'; x.fillRect(0, 0, W, H)
    x.drawImage(img, 0, 0, W, H)
    return { W, H, data: Array.from(x.getImageData(0, 0, W, H).data) }
  }, { url, W })
}
const painted = (d, i) => 255 * 3 - (d[i] + d[i + 1] + d[i + 2]) > 30
function stats(p, meta) {
  const [x0, y0, x1, y1] = meta.text
  const b = meta.bleed || 0
  // cm -> px; the SVG may carry a bleed on every side, y runs down
  const sx = p.W / (meta.pw + 2 * b), sy = p.H / (meta.ph + 2 * b)
  const tx0 = Math.ceil((x0 + b) * sx), tx1 = Math.floor((x1 + b) * sx)
  const ty0 = Math.ceil((meta.ph - y1 + b) * sy), ty1 = Math.floor((meta.ph - y0 + b) * sy)
  let ink = 0, text = 0, tn = 0
  for (let y = 0; y < p.H; y++) for (let x = 0; x < p.W; x++) {
    const i = 4 * (y * p.W + x)
    const on = painted(p.data, i)
    if (on) ink++
    if (x >= tx0 && x < tx1 && y >= ty0 && y < ty1) { tn++; if (on) text++ }
  }
  return { ink: ink / (p.W * p.H), text: tn ? text / tn : 0 }
}

let bad = 0
console.log('page'.padEnd(24), 'ink base', ' ink new', 'text base', ' text new', '    diff', '')
for (const n of names) {
  const nf = path.join(newDir, n + '.svg')
  if (!fs.existsSync(nf)) { console.log(n.padEnd(24), 'MISSING in', newDir); bad++; continue }
  const meta = JSON.parse(fs.readFileSync(path.join(baseDir, n + '.json')))
  const a = await pixels(path.join(baseDir, n + '.svg')), b = await pixels(nf)
  const sa = stats(a, meta), sb = stats(b, meta)
  let diff = 0
  if (a.W === b.W && a.H === b.H) {
    for (let i = 0; i < a.data.length; i += 4) {
      if (Math.abs(a.data[i] - b.data[i]) + Math.abs(a.data[i + 1] - b.data[i + 1]) + Math.abs(a.data[i + 2] - b.data[i + 2]) > 30) diff++
    }
    diff /= a.W * a.H
  } else diff = 1
  const pct = (v) => (100 * v).toFixed(2).padStart(8) + '%'
  const reasons = []
  if (sb.text > Math.max(0.002, sa.text * 1.5)) reasons.push('paint in the text block')
  if (Math.abs(sb.ink - sa.ink) > 0.3 * sa.ink) reasons.push('ink changed by more than 30%')
  if (strict && diff > 0.005) reasons.push('looks different')
  if (reasons.length) bad++
  console.log(n.padEnd(24), pct(sa.ink), pct(sb.ink), pct(sa.text), pct(sb.text), pct(diff), reasons.length ? 'FAIL: ' + reasons.join(', ') : 'ok')
}
await browser.close()
process.exit(bad ? 1 : 0)
