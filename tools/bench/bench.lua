-- Speed and size of a fixed set of pages, drawn through florilegium-svg.lua (no TeX).
--   lua5.4 tools/bench/bench.lua [OUTDIR] [REPEAT]
-- Prints, per page, the CPU seconds (best of REPEAT, default 1), the KB of SVG and how much
-- the Lua heap grew; with OUTDIR, also writes each page there as NAME.svg and its text block
-- as NAME.json, for tools/bench/pixcheck.mjs to compare against another build.
-- Copyright (c) 2026 Kevin Raymond. MIT License: see LICENSE or florilegium.sty.
package.path = "./?.lua;" .. package.path
local svg = require("florilegium-svg")
local PAGES = {
  { "flora-1", { seed = 1 } },
  { "flora-2-last", { seed = 2, textend = "120mm" } },
  { "flora-3-autumn-mirror", { seed = 3, season = "autumn", twoside = true, page = 2 } },
  { "flora-4-d04", { seed = 4, density = 0.4 } },
  { "geometric-5", { seed = 5, theme = "geometric" } },
  { "math-6", { seed = 6, theme = "math" } },
  { "forest-7", { seed = 7, theme = "forest" } },
  { "forest-8-last-autumn", { seed = 8, theme = "forest", textend = "120mm", season = "autumn" } },
}
local out, rep = arg[1] ~= "" and arg[1] or nil, tonumber(arg[2] or "1")
if out then os.execute("mkdir -p '" .. out .. "'") end
local total_t, total_b = 0, 0
print(string.format("%-24s %8s %9s %9s", "page", "cpu s", "SVG KB", "heap +MB"))
for _, p in ipairs(PAGES) do
  local best, s, g = math.huge, nil, nil
  local peak = 0
  for _ = 1, rep do
    collectgarbage("collect")
    local m0 = collectgarbage("count")
    local t = os.clock()
    s, g = svg.page(p[2])
    best = math.min(best, os.clock() - t)
    peak = math.max(peak, collectgarbage("count") - m0)
  end
  total_t, total_b = total_t + best, total_b + #s
  print(string.format("%-24s %8.2f %9d %9.1f", p[1], best, #s // 1024, peak / 1024))
  if out then
    local f = assert(io.open(out .. "/" .. p[1] .. ".svg", "w")) f:write(s) f:close()
    -- the text block in cm from the paper's lower left, as the reader sees it (mirror undone)
    local x0, x1 = g.textleft, g.textright
    if g.mirror then x0, x1 = g.pw - g.textright, g.pw - g.textleft end
    local y0 = p[2].textend and (g.ytop - svg.sp(p[2].textend) * 2.54 / (72.27 * 65536)) or g.ybot
    f = assert(io.open(out .. "/" .. p[1] .. ".json", "w"))
    f:write(string.format('{"pw":%.4f,"ph":%.4f,"text":[%.4f,%.4f,%.4f,%.4f],"bleed":%.4f}', g.pw, g.ph, x0, y0, x1, g.ytop, g.bleed or 0))
    f:close()
  end
end
print(string.format("%-24s %8.2f %9d", "total", total_t, total_b // 1024))
