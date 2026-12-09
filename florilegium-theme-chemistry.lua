-- florilegium-theme-chemistry.lua -- a theme for florilegium that is not a plant: the
-- laboratory, as separate figures down the margin and across the bottom of the page.
-- Copyright (c) 2026 Kevin Raymond. MIT License: see LICENSE or florilegium.sty.
--
-- Glassware, models of molecules and atoms (florilegium-chemistry.lua draws them), each on
-- its own with paper around it, laid out as florilegium-theme-math.lua lays out its figures:
--   - in the corner where the column meets the bottom, one large figure: a flask, a
--     retort, a cube of rock salt, caffeine;
--   - down the column, one or two series toward that corner, each figure larger than the
--     one before: the atoms in the order of their numbers, or one vessel filling up. No
--     arrow joins them, since an arrow between two substances says that one becomes the
--     other;
--   - along the bottom, glassware standing in a row on a shelf, a hairline in the accent;
--   - and everywhere else, largest hole first, more of the figures, and a few bubbles.
-- The glassware stands upright and nothing overlaps. Like the garden, the page fills
-- whatever space is left: the column, the band along the bottom, the space under the
-- text. density sets how many things there are; at 0.05 the corner figure and little else.
-- Nothing is set by TeX, so florilegium-svg.lua draws the whole page.
-- The same figures by name for \florilegiumdraw (\florilegiumdraw{conical}{1.5}, the size
-- the radius of the figure's disc in cm) and \florilegiumbloom[retort]. A table after the
-- size sets what a figure otherwise chooses for itself:
--   glassware  fill (0..1), tone (0..1, how dark the liquid is), copper (true: the liquid
--              in the accent), bubbles (how many), tilt (degrees; the liquid stays level)
--   burner     flame (its height, about 1), sway, tilt
--   models     yaw, pitch (degrees); the flat ones spin (degrees)
--   atom       z (the element's number, 1 to 10), turn (degrees)
-- Use: \usepackage[grown,theme=chemistry]{florilegium}. theme=glass grows the same glassware
-- as a plant (florilegium-theme-glass.lua).

local ink = require("florilegium-ink")
local chem = require("florilegium-chemistry")
local M = {}
M.version = "2.1.0"                 -- the release; florilegium.lua checks that every file has the same

local sin, sqrt, pi, floor, max, min = math.sin, math.sqrt, math.pi, math.floor, math.max, math.min
local tone, white = ink.tone, ink.white
local FIG = chem.figures

-- on a page the accent is kept for one liquid in six, so that it stays an accent
local COPPER = 0.16
local function params(name, L, set)
  local p = FIG[name].pick(L)
  if p.copper ~= nil then p.copper = L.chance(COPPER) end
  for k, v in pairs(set or {}) do p[k] = v end
  return p
end

-- the series: one thing changing from figure to figure down the column
local SERIES = {
  -- the atoms in the order of their numbers
  atoms = { n = 10, pick = function(L) return { turn = L.range(0, 180) } end,
    draw = function(rng, R, i, p) FIG.atom.draw(rng, R, { z = i, turn = p.turn + 23 * i }) end },
  -- one vessel filling up
  filling = { n = 5, pick = function(L)
      return { name = L.pick({ "conical", "roundflask", "beaker", "cylinder" }), tone = L.range(0.38, 0.5), copper = L.chance(0.3) }
    end,
    draw = function(rng, R, i, p)
      FIG[p.name].draw(rng, R, { fill = 0.12 + 0.17 * (i - 1), tone = p.tone, copper = p.copper, bubbles = 0, tilt = 0 })
    end },
}
local SERIES_ORDER = { "atoms", "filling" }
local CORNER = { "roundflask", "conical", "retort", "salt", "caffeine", "bottle" }
local SHELF = { "beaker", "conical", "roundflask", "testtube", "bottle", "cylinder", "volumetric", "burner", "funnel" }

-- ---------------------------------------------------------------- the page
-- Called by grow.page with the page (g) and florilegium-grow.lua. Returns { captions = {} }
-- (and { rec, total } in the animation); the page sets nothing in TeX.
function M.page(g, grow)
  local rng = ink.rng(g.seed * 7919 + 47)
  local layout = rng.fork()
  ink.set_transform(ink.page_transform(g.mirror and g.pw))
  local D = g.density or 1
  local anim = g.anim
  if anim then ink.record(true) end
  local _, col, foot, spill = grow.regions(g, layout)
  -- the band along the bottom runs further than the garden's footer
  foot = { foot[1], foot[2], g.textleft + (g.textright - g.textleft) * 0.72, foot[4] }
  local regions = { col, foot, spill }
  local fld = grow.field(regions)
  local gx, gy, free, disc, free_at = fld.x, fld.y, fld.free, fld.disc, fld.free_at
  disc(g.colright - 0.5, g.headrule + 0.1, 0.7, 1)        -- the header's fleuron
  local fwd = g.mirror and -1 or 1                         -- the reading direction, in layout x
  local events = {}
  local counts = {}
  for _, n in ipairs(chem.figure_order) do counts[n] = 0 end

  local BLOOM = { 0.3, 0.55, 0.75, 0.9 }
  local function event()
    local e = { t0 = 0.3 + 0.12 * #events, dur = 0.35 }
    events[#events + 1] = e
    return e
  end
  local function place(e, x, y, fn)
    ink.layer(5)
    if anim then
      local r0, l0 = rng.save(), layout.save()
      for k = 1, #BLOOM do
        ink.tag({ e, (k - 1) / #BLOOM, k / #BLOOM })
        ink.push() ink.translate(x, y) ink.scale(BLOOM[k]) fn() ink.pop()
        rng.load(r0) layout.load(l0)
      end
      ink.tag({ e, 1 })
    end
    ink.push() ink.translate(x, y) fn() ink.pop()
    if anim then ink.tag({ e, 0 }) end
  end
  -- a figure in its disc. Glassware has a hand (a spout, a retort's neck), so on a mirrored
  -- page the mirror is undone for it.
  local function figure(name, x, y, R, accent, set)
    local f = FIG[name]
    local p = params(name, layout, set)
    place(event(), x, y, function()
      if g.mirror and f.kind == "glass" then ink.scale(-1, 1) end
      if accent then ink.in_accent(function() f.draw(rng.fork(), R, p) end) else f.draw(rng.fork(), R, p) end
    end)
    counts[name] = (counts[name] or 0) + 1
  end
  -- a bubble, or two or three rising, the smallest lowest: bubbles merge as they rise
  local function bubbles(x, y, r)
    local n = layout.int(1, 3)
    local lean = layout.sym(0.5)
    place(event(), x, y, function()
      for k = 1, n do
        local rk = r * (1 - 0.28 * (n - k))
        local bx, by = lean * r * (k - 1) * 1.1, (k - 1) * 1.9 * r - (n - 1) * 0.9 * r
        ink.circle(bx, by, rk) ink.fill(tone(0.86), 0.5, true)
        ink.circle(bx, by, rk) ink.stroke(tone(0.2), 0.3, 0.85)
        ink.circle(bx - 0.32 * rk, by + 0.32 * rk, 0.24 * rk) ink.fill(white, 0.9)
      end
    end)
  end

  -- 1. the corner figure, where the column meets the bottom
  local cw = col[3] - col[1]
  do
    local R = min(2.1, cw * 0.36) * (0.7 + 0.3 * D)
    local x, y = col[1] + R + 0.15, col[2] + R + 0.1
    local name = CORNER[layout.int(1, #CORNER)]
    if free_at(x, y) >= R * 0.9 then
      figure(name, x, y, R, false, FIG[name].kind == "glass" and { fill = layout.range(0.35, 0.55), bubbles = layout.int(2, 5) } or nil)
      disc(x, y, R + 0.15, 1)
    end
  end

  -- marks: a small copper atom beside each heading; \florilegiumbloom[name] a figure
  for _, mk in ipairs(g.marks or {}) do
    local heading = mk.kind == "heading"
    local R = heading and (mk.arg == 1 and 0.42 or 0.32) or 0.6
    local x, y = g.colright - R - 0.25, mk.y + 0.12
    if (heading or mk.kind == "bloom") and free_at(x, y) >= R + 0.05 then
      if heading then figure("atom", x, y, R, true, { z = mk.arg == 1 and 6 or 1 })
      else figure(FIG[mk.arg] and mk.arg or "conical", x, y, R) end
      disc(x, y, R + 0.12, 1)
    end
  end

  -- a headpiece's vine (\florilegiumheadpiece) carries flora's leaflets, as on a themed
  -- garden's page; drawn under everything, in every frame
  for _, mk in ipairs(g.marks or {}) do
    if mk.kind == "headpiece" and g.headpiece then
      local layer, tag = ink.layer(-1), ink.tag(nil)
      g.headpiece(mk, function(r, L) ink.scale(L) grow.flora.leaflet(r) end)
      ink.layer(layer) ink.tag(tag)
    end
  end

  -- 2. a series or two down the column toward the corner, each figure larger than the
  -- one before
  local nser = D >= 0.5 and 2 or D >= 0.15 and 1 or 0
  local first_series = layout.int(1, #SERIES_ORDER)
  for f = 1, nser do
    local ser = SERIES[SERIES_ORDER[(first_series + f - 2) % #SERIES_ORDER + 1]]
    local k = min(ser.n, layout.int(3, 5))
    local first = layout.int(1, ser.n - k + 1)
    local p = ser.pick(layout)
    local R0, grow_by = layout.range(0.44, 0.56), layout.range(1.12, 1.22)
    local sway, ph = layout.range(0.15, 0.45), layout.range(0, 2 * pi)
    local top = col[4] - 0.5 - (f - 1) * (col[4] - col[2]) * layout.range(0.3, 0.45)
    local x0 = col[1] + cw * layout.range(0.35, 0.65)
    -- the highest start in this stretch where the whole run fits
    local best
    for y0 = top, col[2] + 4, -0.2 do
      local pts, y, R, ok = {}, y0, R0, true
      for i = 1, k do
        local x = x0 + sway * sin(ph + 1.3 * i)
        if free_at(x, y) < R + 0.2 then ok = false break end
        pts[i] = { x, y, R }
        y = y - R - 0.5 - R * grow_by
        R = R * grow_by
      end
      if ok then best = pts break end
    end
    if best then
      for i, c in ipairs(best) do
        place(event(), c[1], c[2], function()
          if g.mirror and ser == SERIES.filling then ink.scale(-1, 1) end
          ser.draw(rng.fork(), c[3], first + i - 1, p)
        end)
        disc(c[1], c[2], c[3] + 0.14, 1)
      end
    end
  end

  -- 3. glassware standing in a row along the bottom, in reading order, smaller as it goes
  if D >= 0.1 then
    local base, room = foot[2] + 0.12, foot[4] - foot[2] - 0.2
    local x = fwd > 0 and foot[1] + 0.35 or foot[3] - 0.35
    local stop = fwd > 0 and foot[3] - 0.2 or foot[1] + 0.2
    local H = room
    local last
    local from, to = x, nil
    for _ = 1, 24 do
      if (stop - x) * fwd < 0.5 or H < 0.45 then break end
      local name = SHELF[layout.int(1, #SHELF)]
      if name == last then name = SHELF[layout.int(1, #SHELF)] end
      last = name
      local p = params(name, layout)
      p.tilt = 0
      local h = H * layout.range(0.72, 1.0)
      local w = chem.aspect(name, p) * h
      local cx = x + fwd * w / 2
      if (stop - x) * fwd >= w and free_at(cx, base + h / 2) >= min(w, h) * 0.3 then
        place(event(), cx, base, function()
          if g.mirror then ink.scale(-1, 1) end
          chem.standing(name, rng.fork(), h, p)
        end)
        counts[name] = (counts[name] or 0) + 1
        for u = 0, 1.001, 0.25 do disc(cx, base + h * u, max(w / 2, 0.2) + 0.1, 1) end
        x = x + fwd * (w + layout.range(0.4, 0.8) / sqrt(D))
        to = cx + fwd * (w / 2 + 0.2)
      else
        x = x + fwd * 0.5
      end
      H = max(0.6 * room, H * 0.97)
    end
    if to then
      ink.layer(4)
      ink.moveto(from - fwd * 0.2, base - 0.03) ink.lineto(to, base - 0.03) ink.stroke(ink.accent(0), 0.4, 0.9)
    end
  end

  -- 4. the rest, largest hole first: a figure with paper around it, or a few bubbles
  local area = 0
  for _, r in ipairs(regions) do area = area + (r[3] - r[1]) * (r[4] - r[2]) end
  local NMAX = floor(D * area / 5 + 0.5)
  local MINF = 0.2 / sqrt(D)
  local n = 0
  while n < NMAX do
    local best, bi = -1, nil
    for i = 1, #gx do
      local v = free[i] * layout.range(0.85, 1.15)
      if v > best then best, bi = v, i end
    end
    if not bi or free[bi] < MINF then break end
    local f, x, y = free[bi], gx[bi], gy[bi]
    -- larger toward the corner, smaller up the column and out along the bottom
    local reach = (y - col[2]) / (col[4] - col[2]) + max(0, (x - col[3]) * fwd) / max(1, foot[3] - foot[1])
    f = f * (1.1 - 0.45 * min(1, reach))
    if f > 0.58 then
      -- a figure, by its weight, not one there are already enough of, and one that this
      -- hole is large enough for
      local name, total, R = nil, 0, min(f * 0.9, 1.35)
      for _, c in ipairs(chem.figure_order) do
        local fg = FIG[c]
        if fg.w > 0 and counts[c] < fg.max and R >= fg.r[1] * 0.8 then total = total + fg.w end
      end
      local u = layout.u() * total
      for _, c in ipairs(chem.figure_order) do
        local fg = FIG[c]
        if fg.w > 0 and counts[c] < fg.max and R >= fg.r[1] * 0.8 then
          u = u - fg.w
          if u <= 0 then name = c break end
        end
      end
      if name then
        R = min(R, FIG[name].r[2])
        figure(name, x, y, R)
        disc(x, y, R + 0.13, 1)
        n = n + 1
      else
        disc(x, y, f, 1)
      end
    elseif f > 0.16 and layout.chance(0.35) then
      local r = min(f * 0.4, 0.13) * layout.range(0.7, 1.0)
      bubbles(x, y, r)
      disc(x, y, max(3 * r, 0.3), 1)
      n = n + 1
    else
      disc(x, y, max(f, 0.3), 1)
    end
  end

  if texio then texio.write_nl(string.format("florilegium: %d figures from the laboratory", #events)) end
  if anim then
    local total = 0
    for _, e in ipairs(events) do total = max(total, e.t0 + e.dur) end
    return { rec = ink.take_recording(), total = max(total, 0.5), captions = {} }
  end
  ink.flush()
  return { captions = {} }
end

-- every figure on its own too: \florilegiumdraw{conical}{1.5, {fill=0.4}}
M.flora = { hedera = chem.fleuron }
for _, name in ipairs(chem.figure_order) do
  local f = FIG[name]
  M.flora[name] = function(rng, R, o)
    local p = f.pick(rng)
    for k, v in pairs(o or {}) do p[k] = v end
    f.draw(rng, R, p)
  end
end

return M
