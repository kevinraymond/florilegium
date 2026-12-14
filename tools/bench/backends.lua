-- The two ways to an SVG draw the same picture: ink writing SVG itself (the default in
-- florilegium-svg.lua: relative paths in tenths of a bp, paint in classes) and ink writing PDF
-- operators that florilegium-svg.lua translates (o.pdf, the operators LuaLaTeX gets). Ten varied
-- pages; each must have as many paths and clips both ways, and then look the same in Chromium
-- (tools/bench/pixcheck.mjs --strict, which needs Node and Playwright).
--   lua5.4 tools/bench/backends.lua [OUTDIR]       (default build/backends: OUTDIR/pdf, OUTDIR/svg)
-- Copyright (c) 2026 Kevin Raymond. MIT License: see LICENSE or florilegium.sty.
package.path = "./?.lua;" .. package.path
local svg = require("florilegium-svg")
local out = arg[1] or "build/backends"
os.execute("mkdir -p '" .. out .. "/pdf' '" .. out .. "/svg'")
local bad = 0
local cases = {
  { "authored", { seed = 10, authored = true } },
  { "bleed-spring", { seed = 9, season = "spring", bleed = "5mm", background = "fefdfb" } },
  { "density04", { seed = 4, density = 0.4 } },
  { "flora", { seed = 1 } },
  { "forest", { seed = 7, theme = "forest" } },
  { "geometric", { seed = 5, theme = "geometric" } },
  { "intensity-nohead", { seed = 11, intensity = 0.4, visitors = false, head = false } },
  { "last", { seed = 2, textend = "120mm" } },
  { "math", { seed = 6, theme = "math" } },
  { "mirror-autumn", { seed = 3, season = "autumn", twoside = true, page = 2 } },
}
local function count(s, pat) return select(2, s:gsub(pat, "")) end
local function write(file, s) local f = assert(io.open(file, "w")) f:write(s) f:close() end
for _, c in ipairs(cases) do
  local name, o = c[1], c[2]
  local po = { pdf = true } for k, v in pairs(o) do po[k] = v end
  local a, g = svg.page(po)
  local b = svg.page(o)
  local np, nc = { count(a, "<path "), count(b, "<path ") }, { count(a, "<clipPath "), count(b, "<clipPath ") }
  local same = np[1] == np[2] and nc[1] == nc[2]
  print(string.format("%-18s paths %6d %6d  clips %4d %4d  KB %6d %6d  %s", name, np[1], np[2], nc[1], nc[2], #a // 1024, #b // 1024,
    same and "ok" or "DIFFERENT"))
  if not same then bad = bad + 1 end
  write(out .. "/pdf/" .. name .. ".svg", a)
  write(out .. "/svg/" .. name .. ".svg", b)
  -- the text block for pixcheck, as tools/bench/bench.lua writes it
  local x0, x1 = g.textleft, g.textright
  if g.mirror then x0, x1 = g.pw - g.textright, g.pw - g.textleft end
  local y0 = o.textend and (g.ytop - svg.sp(o.textend) * 2.54 / (72.27 * 65536)) or g.ybot
  local meta = string.format('{"pw":%.4f,"ph":%.4f,"text":[%.4f,%.4f,%.4f,%.4f],"bleed":%.4f}', g.pw, g.ph, x0, y0, x1, g.ytop, g.bleed or 0)
  write(out .. "/pdf/" .. name .. ".json", meta)
  write(out .. "/svg/" .. name .. ".json", meta)
end
local ok = os.execute("node tools/bench/pixcheck.mjs '" .. out .. "/pdf' '" .. out .. "/svg' --strict")
if not ok then bad = bad + 1 end
os.exit(bad == 0 and 0 or 1)
