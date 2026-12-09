-- florilegium-chemistry.lua -- laboratory glassware and molecule models for florilegium's
-- chemistry theme, drawn with florilegium-ink.lua.
-- Copyright (c) 2026 Kevin Raymond. MIT License: see LICENSE or florilegium.sty.
--
-- Glass in a dark line with a pale wash, the liquid a granulated wash in the ink or the
-- accent, and models of balls and sticks. Each figure draws inside a disc of radius R (cm)
-- around the origin.
--   figures    FIG[name] = { kind, pick(layout) -> parameters, draw(rng, R, p), w, max,
--              r = {Rmin, Rmax} }; joined(name, rng, L, p) draws a vessel by its mouth, and
--              tube(pts, width) the glass tubing that runs to it
--   glassware  test tube, beaker, conical flask, round-bottomed flask, volumetric flask,
--              graduated cylinder, retort, funnel, burette, reagent bottle, and a burner.
--              A vessel stands along +y. Its liquid lies level on the page however the
--              frame is turned (p.tilt, a rotated TikZ scope, a stem's angle), since the
--              surface is laid out in the page's frame and clipped to the glass.
--   models     water, ammonia, methane, carbon dioxide, ethanol, benzene, and a cube of
--              rock salt; lying flat, naphthalene, caffeine, vanillin and aspirin; and the
--              atom of the first ten elements. The angles are the ideal ones a model kit has (the tetrahedral
--              angle, 120 and 180 degrees) and the sticks have a kit's lengths, so a model
--              shows how the atoms are joined and not measured distances. A kit's colors
--              are read in two inks: carbon dark, hydrogen pale, nitrogen in the ink,
--              oxygen in the accent. The atoms differ in size too.
-- florilegium-theme-chemistry.lua hands these to \florilegiumdraw by name.

local ink = require("florilegium-ink")
local flora = require("florilegium-flora")
local M = {}
M.version = "2.2.0"                 -- the release; florilegium.lua checks that every file has the same

local sin, cos, sqrt, pi, max, min, atan, huge = math.sin, math.cos, math.sqrt, math.pi, math.max, math.min, math.atan, math.huge
local tone, mottle, white = ink.tone, flora.mottle, ink.white
local rad = pi / 180
local function lerp(a, b, t) return a + (b - a) * t end
local function ghost() return ink.get_lift() > 0.3 end
local function fine(u) return ink.unit() > (u or 0.25) and not ghost() end
local function lw(k) return k * ink.unit() end          -- a line width that scales with the figure

-- ---------------------------------------------------------------- outlines
local function arc(out, cx, cy, r, a0, a1, n)
  for i = 0, n do
    local a = (a0 + (a1 - a0) * i / n) * rad
    out[#out + 1] = { cx + r * cos(a), cy + r * sin(a) }
  end
  return out
end

-- a polyline with its marked corners rounded: a point { x, y, r } is cut back by r along
-- both of its sides, and a quadratic curve joins the two cuts
local function rounded(pts)
  local out = {}
  for i, p in ipairs(pts) do
    local a, b = pts[i - 1], pts[i + 1]
    if p[3] and a and b then
      local la, lb = sqrt((a[1] - p[1]) ^ 2 + (a[2] - p[2]) ^ 2), sqrt((b[1] - p[1]) ^ 2 + (b[2] - p[2]) ^ 2)
      local ra, rb = min(p[3], 0.45 * la), min(p[3], 0.45 * lb)
      local ax, ay = p[1] + (a[1] - p[1]) * ra / la, p[2] + (a[2] - p[2]) * ra / la
      local bx, by = p[1] + (b[1] - p[1]) * rb / lb, p[2] + (b[2] - p[2]) * rb / lb
      for k = 0, 6 do
        local t = k / 6
        local u = 1 - t
        out[#out + 1] = { u * u * ax + 2 * u * t * p[1] + t * t * bx, u * u * ay + 2 * u * t * p[2] + t * t * by }
      end
    else
      out[#out + 1] = { p[1], p[2] }
    end
  end
  return out
end

-- the wall of a vessel turned on a lathe, from its right half (the bottom's center up to
-- the rim): the left rim, around the bottom, the right rim
local function turned(prof)
  local out = {}
  for i = #prof, 1, -1 do
    if prof[i][1] > 1e-9 then out[#out + 1] = { -prof[i][1], prof[i][2] } end
  end
  for i = 1, #prof do out[#out + 1] = { prof[i][1], prof[i][2] } end
  return out
end

-- the half-width of a turned profile at height y (its last crossing, the wall's)
local function half_at(prof, y)
  local x
  for i = 1, #prof - 1 do
    local a, b = prof[i], prof[i + 1]
    if (a[2] - y) * (b[2] - y) <= 0 and a[2] ~= b[2] then x = lerp(a[1], b[1], (y - a[2]) / (b[2] - a[2])) end
  end
  return x
end

-- the angle (degrees) to turn the local frame by so that its +y is up on the page
local function level()
  local T = ink.get_transform()
  local phi = atan(T[3], T[1])
  if -sin(phi) * T[2] + cos(phi) * T[4] < 0 then phi = phi + pi end
  return phi / rad
end

-- where the light comes from, as a direction in the local frame: the upper left of the
-- page, however the frame is turned and on a mirrored page too
local function light()
  local T = ink.get_transform()
  local det = T[1] * T[4] - T[3] * T[2]
  local lx, ly = (-T[4] - T[3]) / det, (T[2] + T[1]) / det
  local L = sqrt(lx * lx + ly * ly)
  return lx / L, ly / L
end

-- ---------------------------------------------------------------- glass
-- The liquid of a vessel g, inside the clip of its glass. g.body = { ylo, yhi } is the
-- part of the vessel that holds it, p.fill how full that part is (0..1). Laid out in the
-- page's frame, so the surface is level, and kept below the lowest point of the mouth
-- (unless p.sealed: a vessel joined to a tube holds its liquid whichever way it is turned).
local function liquid(rng, g, p)
  local phi = level()
  local c, s = cos(-phi * rad), sin(-phi * rad)
  local function lv(q) return q[1] * c - q[2] * s, q[1] * s + q[2] * c end
  local xlo, xhi, ylo, yhi = huge, -huge, huge, -huge
  local P = {}
  local function holds(x, y)
    local _, Y = lv({ x, y })
    ylo, yhi = min(ylo, Y), max(yhi, Y)
  end
  for i, q in ipairs(g.inside) do
    local X, Y = lv(q)
    P[i] = { X, Y }
    xlo, xhi = min(xlo, X), max(xhi, X)
    if q[2] >= g.body[1] and q[2] <= g.body[2] then holds(q[1], q[2]) end
    local nx = g.inside[i % #g.inside + 1]
    for _, yb in ipairs(g.body) do
      if (q[2] - yb) * (nx[2] - yb) < 0 then holds(lerp(q[1], nx[1], (yb - q[2]) / (nx[2] - q[2])), yb) end
    end
  end
  local H = yhi - ylo
  local Y0 = ylo + min(p.fill, 0.9995) * H
  if not p.sealed then
    for _, w in ipairs(g.walls) do
      for _, q in ipairs({ w[1], w[#w] }) do
        if q[2] > g.body[1] then
          local _, Y = lv(q)
          Y0 = min(Y0, Y - 0.06 * H)
        end
      end
    end
  end
  if Y0 <= ylo then return end
  -- how wide the surface is: where the glass crosses its height
  local sa, sb = huge, -huge
  if g.round then
    local cx, cy = lv(g.round)
    local d = g.round[3] ^ 2 - (Y0 - cy) ^ 2
    if d > 0 then sa, sb = cx - sqrt(d), cx + sqrt(d) end
  else
    for i = 1, #P do
      local a, b = P[i], P[i % #P + 1]
      if (a[2] - Y0) * (b[2] - Y0) < 0 then
        local X = lerp(a[1], b[1], (Y0 - a[2]) / (b[2] - a[2]))
        sa, sb = min(sa, X), max(sb, X)
      end
    end
  end
  if sb <= sa then return end
  local t0 = p.tone or 0.45
  local function paint()
    ink.push() ink.rotate(phi)
    local box = { { xlo - 1, ylo - 1 }, { xhi + 1, ylo - 1 }, { xhi + 1, Y0 }, { xlo - 1, Y0 } }
    ink.poly(box, true) ink.fill(tone(t0), 0.88)
    if not ghost() then
      ink.poly(box, true) ink.clip()
      mottle(rng, sa - 0.1, ylo, sb + 0.1, Y0, fine() and 9 or 4, 0.16 * (sb - sa + H), t0 - 0.18, t0 + 0.18, fine() and 8 or 0)
      -- the color pools at the bottom
      ink.poly({ { xlo - 1, ylo - 1 }, { xhi + 1, ylo - 1 }, { xhi + 1, ylo + 0.3 * (Y0 - ylo) }, { xlo - 1, ylo + 0.22 * (Y0 - ylo) } }, true)
      ink.fill(tone(t0 - 0.18), 0.22, true)
      ink.unclip()
    end
    -- the surface, seen a little from above
    local mx, rx = (sa + sb) / 2, (sb - sa) / 2
    local ry = min(0.2 * rx, 0.05 * H + 0.04 * rx)
    local top, front = {}, {}
    arc(top, mx, Y0, 1, 0, 360, 24)
    for i, q in ipairs(top) do top[i] = { mx + (q[1] - mx) * rx, Y0 + (q[2] - Y0) * ry } end
    ink.poly(top, true) ink.fill(tone(min(0.96, t0 + 0.32)), 0.95)
    arc(front, mx, Y0, 1, 180, 360, 12)
    for i, q in ipairs(front) do front[i] = { mx + (q[1] - mx) * rx, Y0 + (q[2] - Y0) * ry } end
    ink.poly(front) ink.stroke(tone(t0 - 0.25), lw(0.9), 0.75)
    for _ = 1, p.bubbles or 0 do
      -- smaller near the bottom and larger toward the surface: bubbles merge as they rise
      local up = rng.u()
      local bx, by = mx + rng.sym(0.6) * rx, lerp(ylo + 0.2 * (Y0 - ylo), Y0 - 2 * ry, up)
      local br = rng.range(0.03, 0.07) * (0.5 + 0.5 * up) * (rx + 0.2 * H)
      ink.circle(bx, by, br) ink.fill(white, 0.7)
      ink.circle(bx, by, br) ink.stroke(tone(t0 - 0.25), lw(0.6), 0.7)
    end
    ink.pop()
  end
  if p.copper then ink.in_accent(paint) else paint() end
end

-- a glass wall along an open path: a filled line, a little uneven as a pen leaves it
local function wall(rng, pts, t)
  local n = ink.noise1(rng)
  ink.poly(ink.ribbon(pts, function(u) return t * (1 + 0.25 * n(u * 7)) end), true)
  ink.fill(tone(0.14), 0.92)
end

-- A vessel: g.walls (open paths), g.inside (the closed outline of what it holds), g.t (the
-- wall's thickness), g.body, g.shine and g.shade (paths along which the glass catches the
-- light and turns away from it), g.round = { cx, cy, r } (a bulb that alone holds the liquid)
local function glass(rng, g, p)
  ink.poly(g.inside, true) ink.fill(tone(0.84), 0.3, true)
  ink.poly(g.inside, true) ink.clip()
  if (p.fill or 0) > 0 then
    if g.round then
      local c = arc({}, g.round[1], g.round[2], g.round[3], 0, 360, 32)
      ink.poly(c, true) ink.clip()
      liquid(rng, g, p)
      ink.unclip()
    else
      liquid(rng, g, p)
    end
  end
  -- the shine on the side the light comes from: g.shine lies on the vessel's left
  local side = light() > 0 and -1 or 1
  local function lit(sh)
    local out = {}
    for i, q in ipairs(sh) do out[i] = { side * q[1], q[2] } end
    return out
  end
  for _, sh in ipairs(g.shade or {}) do
    ink.poly(ink.ribbon(lit(sh), function(u) return g.t * 3.2 * sin(pi * u) end), true) ink.fill(tone(0.35), 0.16, true)
  end
  for _, sh in ipairs(g.shine or {}) do
    ink.poly(ink.ribbon(lit(sh), function(u) return g.t * 2.6 * sin(pi * u) ^ 0.7 end), true) ink.fill(white, 0.8)
  end
  ink.unclip()
  for _, w in ipairs(g.walls) do
    wall(rng, w, g.t)
    if not g.plain then
      ink.circle(w[1][1], w[1][2], 0.8 * g.t) ink.circle(w[#w][1], w[#w][2], 0.8 * g.t)   -- the rim, fire-polished
      ink.fill(tone(0.14), 0.92)
    end
  end
end

-- where the light falls on a turned vessel and where it leaves it: along the wall between
-- two heights, a part of the half-width in from the left and from the right
local function lights(g, prof, y0, y1)
  local shine, shade = {}, {}
  for i = 0, 10 do
    local y = lerp(y0, y1, i / 10)
    local x = half_at(prof, y)
    if x then
      shine[#shine + 1] = { -x + min(0.3 * x, 4 * g.t), y }
      shade[#shade + 1] = { x - min(0.28 * x, 4 * g.t), y }
    end
  end
  g.shine, g.shade = { shine }, { shade }
end

-- graduations on the right of a turned vessel: n marks from y0 to y1, every `long`th longer
local function ticks(g, prof, y0, y1, n, long)
  if not fine(0.3) then return end
  for i = 0, n do
    local y = lerp(y0, y1, i / n)
    local x = half_at(prof, y) - 0.7 * g.t
    local len = min(1.1 * x, (i % long == 0 and 5.5 or 3) * g.t)
    ink.poly({ { x, y - 0.2 * g.t }, { x - len, y - 0.2 * g.t }, { x - len, y + 0.2 * g.t }, { x, y + 0.2 * g.t } }, true)
  end
  ink.fill(tone(0.2), 0.7)
end

-- a stopper or a stopcock: a solid piece in the accent with a light along its top
local function copper(pts, smooth)
  if smooth then ink.smooth(pts, true) else ink.poly(pts, true) end
  ink.fill(ink.accent(0.08))
  if smooth then ink.smooth(pts, true) else ink.poly(pts, true) end
  ink.stroke(ink.accent(-0.45), lw(0.7), 0.8)
end

-- the middle of a set of paths and how far they reach from it
local function bounds(paths)
  local x0, x1, y0, y1 = huge, -huge, huge, -huge
  for _, pts in ipairs(paths) do
    for _, q in ipairs(pts) do x0, x1, y0, y1 = min(x0, q[1]), max(x1, q[1]), min(y0, q[2]), max(y1, q[2]) end
  end
  local cx, cy, r = (x0 + x1) / 2, (y0 + y1) / 2, 0
  for _, pts in ipairs(paths) do
    for _, q in ipairs(pts) do r = max(r, sqrt((q[1] - cx) ^ 2 + (q[2] - cy) ^ 2)) end
  end
  return cx, cy, r
end

-- A figure from a vessel's geometry: build(p) -> g in the vessel's own units, standing
-- on y = 0, with g.extra (paths that only count for its size), g.under(rng) and
-- g.over(rng) (what is drawn behind and in front of the glass)
local function vessel(build)
  return function(p)
    local g = build(p)
    local all = {}
    for _, w in ipairs(g.walls) do all[#all + 1] = w end
    for _, e in ipairs(g.extra or {}) do all[#all + 1] = e end
    return { paths = all, paint = function(rng)
      if g.under then g.under(rng) end
      glass(rng, g, p)
      if g.over then g.over(rng) end
    end }
  end
end
-- a shape (what a figure's shape(p) returns) in a disc of radius R around the origin
local function in_disc(shape)
  return function(rng, R, p)
    local sh = shape(p)
    local cx, cy, rm = bounds(sh.paths)
    ink.push()
    if (p.tilt or 0) ~= 0 then ink.rotate(p.tilt) end
    ink.scale(0.97 * R / rm) ink.translate(-cx, -cy)
    sh.paint(rng)
    ink.pop()
  end
end

-- what a vessel's liquid is: how full, how dark, in the ink or the accent, how many bubbles
local function contents(lo, hi)
  return function(L)
    return { fill = L.range(lo, hi), tone = L.range(0.36, 0.52), copper = L.chance(0.3), bubbles = L.int(0, 3), tilt = 0 }
  end
end

local FIG = {}

FIG.testtube = {
  kind = "glass", w = 2, max = 4, r = { 0.5, 1.1 }, pick = contents(0.25, 0.6),
  build = (function(p)
    local prof = arc({}, 0, 0.16, 0.16, -90, 0, 8)
    prof[#prof + 1] = { 0.16, 1.63, 0.05 }
    prof[#prof + 1] = { 0.195, 1.69 }
    prof = rounded(prof)
    local g = { t = 0.026, body = { 0, 1.62 } }
    g.walls = { turned(prof) }
    g.inside = g.walls[1]
    lights(g, prof, 0.2, 1.5)
    return g
  end),
}

FIG.beaker = {
  kind = "glass", w = 2, max = 3, r = { 0.5, 1.2 }, pick = contents(0.3, 0.75),
  build = (function(p)
    local prof = rounded({ { 0, 0 }, { 0.5, 0, 0.1 }, { 0.5, 1.13, 0.05 }, { 0.54, 1.2 } })
    local g = { t = 0.03, body = { 0, 1.12 } }
    local w = turned(prof)
    w[1] = { -0.65, 1.21 }                                 -- the spout
    g.walls, g.inside = { w }, w
    lights(g, prof, 0.15, 1.0)
    g.over = function() ticks(g, prof, 0.25, 0.95, 7, 7) end
    return g
  end),
}

FIG.conical = {
  kind = "glass", w = 3, max = 3, r = { 0.55, 1.3 }, pick = contents(0.25, 0.6),
  build = (function(p)
    local prof = rounded({ { 0, 0 }, { 0.6, 0, 0.12 }, { 0.15, 0.98, 0.14 }, { 0.15, 1.31, 0.05 }, { 0.19, 1.37 } })
    local g = { t = 0.03, body = { 0, 0.98 } }
    g.walls = { turned(prof) }
    g.inside = g.walls[1]
    lights(g, prof, 0.12, 1.2)
    g.over = function() ticks(g, prof, 0.25, 0.7, 3, 1) end
    return g
  end),
}

FIG.roundflask = {
  kind = "glass", w = 3, max = 3, r = { 0.55, 1.3 }, pick = contents(0.25, 0.55),
  build = (function(p)
    local prof = arc({}, 0, 0.55, 0.55, -90, 62, 16)
    prof[#prof][3] = 0.05
    prof[#prof + 1] = { 0.15, 1.15, 0.08 }
    prof[#prof + 1] = { 0.15, 1.56, 0.05 }
    prof[#prof + 1] = { 0.19, 1.62 }
    prof = rounded(prof)
    local g = { t = 0.03, body = { 0, 1.02 } }
    g.walls = { turned(prof) }
    g.inside = g.walls[1]
    lights(g, prof, 0.2, 1.45)
    return g
  end),
}

-- a volumetric flask holds one volume, up to the ring on its neck, and is drawn full to it
FIG.volumetric = {
  kind = "glass", w = 2, max = 2, r = { 0.6, 1.4 },
  pick = function(L) return { fill = 1, tone = L.range(0.4, 0.55), copper = L.chance(0.3), bubbles = 0, tilt = 0 } end,
  build = (function(p)
    local prof = { { 0, 0.03 } }
    arc(prof, 0, 0.5, 0.5, -70, 64, 16)
    prof[#prof][3] = 0.05
    prof[#prof + 1] = { 0.075, 1.08, 0.1 }
    prof[#prof + 1] = { 0.075, 1.96, 0.03 }
    prof[#prof + 1] = { 0.1, 2.0 }
    prof = rounded(prof)
    local g = { t = 0.026, body = { 0.03, 1.55 } }
    g.walls = { turned(prof) }
    g.inside = g.walls[1]
    lights(g, prof, 0.15, 1.85)
    local stopper = { { -0.06, 1.88 }, { 0.06, 1.88 }, { 0.085, 2.03 }, { 0.14, 2.03 }, { 0.14, 2.12 }, { -0.14, 2.12 }, { -0.14, 2.03 }, { -0.085, 2.03 } }
    g.extra = { stopper }
    g.over = function()
      ink.poly({ { -0.075, 1.543 }, { 0.075, 1.543 }, { 0.075, 1.557 }, { -0.075, 1.557 } }, true) ink.fill(tone(0.12), 0.9)
      copper(stopper)
    end
    return g
  end),
}

FIG.cylinder = {
  kind = "glass", w = 2, max = 2, r = { 0.6, 1.4 }, pick = contents(0.3, 0.8),
  build = (function(p)
    local prof = rounded({ { 0, 0.09 }, { 0.17, 0.09, 0.04 }, { 0.17, 1.76, 0.04 }, { 0.2, 1.8 } })
    local g = { t = 0.026, body = { 0.09, 1.76 } }
    local w = turned(prof)
    w[1] = { -0.28, 1.81 }                                -- the spout
    g.walls, g.inside = { w }, w
    lights(g, prof, 0.2, 1.65)
    local foot = { { -0.3, 0.09 }, { -0.38, 0 }, { 0.38, 0 }, { 0.3, 0.09 } }
    g.extra = { foot }
    g.under = function(rng)
      ink.poly(foot, true) ink.fill(tone(0.8), 0.45, true)
      wall(rng, { foot[1], foot[2], foot[3], foot[4], foot[1] }, g.t)
    end
    g.over = function() ticks(g, prof, 0.3, 1.6, 14, 7) end
    return g
  end),
}

-- a retort: a bulb whose neck leaves its top, bends over and runs down to one side
FIG.retort = {
  kind = "glass", w = 2, max = 1, r = { 0.7, 1.5 }, pick = contents(0.3, 0.5),
  build = (function(p)
    local r = 0.5
    local C = ink.catmull({ { 0.02, 0.2 }, { 0.1, 0.56 }, { 0.36, 0.84 }, { 0.78, 0.86 }, { 1.2, 0.66 }, { 1.68, 0.34 } }, 8)
    local nrm = ink.normals(C)
    local s, len = ink.arclen(C)
    local U, Lo = {}, {}
    for i, q in ipairs(C) do
      local w = lerp(0.25, 0.075, (s[i] / len) ^ 0.7)
      local u = { q[1] + nrm[i][1] * w, q[2] + nrm[i][2] * w }
      local l = { q[1] - nrm[i][1] * w, q[2] - nrm[i][2] * w }
      if u[1] ^ 2 + u[2] ^ 2 > r * r then U[#U + 1] = u elseif #U > 0 then U = {} end
      if l[1] ^ 2 + l[2] ^ 2 > r * r then Lo[#Lo + 1] = l elseif #Lo > 0 then Lo = {} end
    end
    local au, al = atan(U[1][2], U[1][1]) / rad, atan(Lo[1][2], Lo[1][1]) / rad
    -- the neck runs into the bulb in a curve, as blown glass does
    local w = {}
    for i = #U, 3, -1 do w[#w + 1] = U[i] end
    w[#w + 1] = { U[1][1], U[1][2], 0.14 }
    arc(w, 0, 0, r, au + 16, al + 360 - 16, 28)
    w[#w + 1] = { Lo[1][1], Lo[1][2], 0.14 }
    for i = 3, #Lo do w[#w + 1] = Lo[i] end
    w = rounded(w)
    local g = { t = 0.03, body = { -r, r }, round = { 0, 0, r } }
    g.walls, g.inside = { w }, w
    g.shine = { arc({}, 0, 0, 0.74 * r, 130, 215, 10) }
    g.shade = { arc({}, 0, 0, 0.76 * r, -55, 5, 8) }
    return g
  end),
}

-- a funnel with a little in it still, and the drop that has just left its stem
FIG.funnel = {
  kind = "glass", w = 1.5, max = 2, r = { 0.5, 1.1 },
  pick = function(L) return { fill = L.range(0.15, 0.45), tone = L.range(0.36, 0.52), copper = L.chance(0.3), bubbles = 0, tilt = 0 } end,
  build = (function(p)
    local right = rounded({ { 0.62, 1.05 }, { 0.6, 1.0 }, { 0.07, 0.42, 0.08 }, { 0.07, 0.0 } })
    local left = {}
    for i, q in ipairs(right) do left[i] = { -q[1], q[2] } end
    left[#left] = { -0.07, 0.1 }                          -- the stem is cut at a slant
    local inside = {}
    for i = 1, #left do inside[#inside + 1] = left[i] end
    for i = #right, 1, -1 do inside[#inside + 1] = right[i] end
    local g = { t = 0.03, body = { 0.42, 1.0 }, walls = { left, right }, inside = inside, stem = true }
    g.shine = { { { -0.42, 0.92 }, { -0.25, 0.74 }, { -0.12, 0.6 } } }
    g.shade = { { { 0.44, 0.92 }, { 0.27, 0.74 }, { 0.13, 0.6 } } }
    local drop = { { 0.0, -0.16 }, { 0.045, -0.3 }, { 0.0, -0.36 }, { -0.045, -0.3 } }
    g.extra = { drop }
    g.over = function()
      local function fall() ink.smooth(drop, true, 0.8) ink.fill(tone(p.tone or 0.45), 0.9) end
      if (p.fill or 0) > 0 then
        if p.copper then ink.in_accent(fall) else fall() end
      end
    end
    return g
  end),
}

-- a burette: a long graduated tube with a tap in the accent above its tip
FIG.burette = {
  kind = "glass", w = 1, max = 1, r = { 0.8, 1.6 }, pick = contents(0.45, 0.9),
  build = (function(p)
    local prof = rounded({ { 0, 0 }, { 0.022, 0 }, { 0.036, 0.28, 0.03 }, { 0.1, 0.5, 0.05 }, { 0.1, 2.26, 0.03 }, { 0.125, 2.3 } })
    local g = { t = 0.022, body = { 0.5, 2.26 } }
    g.walls = { turned(prof) }
    g.inside = g.walls[1]
    lights(g, prof, 0.6, 2.15)
    local key = { { -0.17, 0.3 }, { 0.2, 0.3 }, { 0.2, 0.38 }, { -0.17, 0.38 } }
    local grip = arc({}, 0, 0, 1, 0, 330, 11)
    for i, q in ipairs(grip) do grip[i] = { 0.26 + q[1] * 0.07, 0.34 + q[2] * 0.15 } end
    g.extra = { key, grip }
    g.over = function()
      ticks(g, prof, 0.65, 2.15, 24, 6)
      copper(key) copper(grip, true)
    end
    return g
  end),
}

-- a reagent bottle with a stopper and a blank label
FIG.bottle = {
  kind = "glass", w = 2, max = 2, r = { 0.5, 1.2 }, pick = contents(0.45, 0.85),
  build = (function(p)
    local prof = rounded({ { 0, 0 }, { 0.42, 0, 0.08 }, { 0.42, 0.84, 0.16 }, { 0.14, 1.0, 0.07 }, { 0.14, 1.2 }, { 0.21, 1.25 } })
    local g = { t = 0.032, body = { 0, 0.86 } }
    g.walls = { turned(prof) }
    g.inside = g.walls[1]
    lights(g, prof, 0.1, 0.8)
    local stopper = { { -0.11, 1.1 }, { 0.11, 1.1 }, { 0.135, 1.27 }, { 0.21, 1.29 }, { 0.2, 1.39 }, { -0.2, 1.39 }, { -0.21, 1.29 }, { -0.135, 1.27 } }
    local label = { { -0.25, 0.26 }, { 0.25, 0.26 }, { 0.25, 0.6 }, { -0.25, 0.6 } }
    g.extra = { stopper }
    g.over = function()
      ink.poly(label, true) ink.fill(white, 0.9)
      ink.poly(label, true) ink.stroke(tone(0.14), lw(0.6), 0.8)
      if fine(0.3) then
        ink.poly({ { -0.18, 0.49 }, { 0.16, 0.49 } }) ink.stroke(tone(0.3), lw(0.9), 0.6)
        ink.poly({ { -0.18, 0.38 }, { 0.05, 0.38 } }) ink.stroke(tone(0.3), lw(0.6), 0.6)
      end
      copper(stopper)
    end
    return g
  end),
}

-- a gas burner: a foot, a barrel with its air collar, the gas pipe at the side, and a
-- flame in the accent with a pale cone inside
FIG.burner = {
  kind = "glass", w = 1, max = 1, r = { 0.5, 1.2 },
  pick = function(L) return { flame = L.range(0.8, 1.15), sway = L.sym(0.05), tilt = 0 } end,
  -- its shape in its own units, standing on y = 0: where it reaches, and how it is painted
  shape = function(p)
    local fh = 0.7 * (p.flame or 1)
    local foot = { { -0.36, 0 }, { 0.36, 0 }, { 0.3, 0.07 }, { 0.1, 0.13 }, { -0.1, 0.13 }, { -0.3, 0.07 } }
    return { paths = { foot, { { 0, 0.95 + fh } }, { { 0.6, 0.06 } } }, paint = function(rng)
      -- the gas pipe and its hose
      ink.poly({ { 0.05, 0.17 }, { 0.3, 0.17 }, { 0.3, 0.25 }, { 0.05, 0.25 } }, true) ink.fill(tone(0.22))
      local hose = ink.catmull({ { 0.28, 0.21 }, { 0.4, 0.2 }, { 0.5, 0.12 }, { 0.6, 0.06 } }, 5)
      ink.poly(ink.ribbon(hose, function() return 0.11 end), true) ink.fill(tone(0.5), 0.9)
      -- the barrel, the collar and the foot
      ink.poly({ { -0.065, 0.1 }, { 0.065, 0.1 }, { 0.065, 0.95 }, { -0.065, 0.95 } }, true) ink.fill(tone(0.3))
      ink.poly({ { -0.04, 0.3 }, { -0.022, 0.3 }, { -0.022, 0.9 }, { -0.04, 0.9 } }, true) ink.fill(white, 0.55)
      ink.poly({ { -0.095, 0.26 }, { 0.095, 0.26 }, { 0.095, 0.42 }, { -0.095, 0.42 } }, true) ink.fill(tone(0.16))
      ink.circle(0, 0.34, 0.03) ink.fill(tone(0.9))
      ink.poly(foot, true) ink.fill(tone(0.2))
      ink.poly({ { -0.28, 0.045 }, { 0.2, 0.045 }, { 0.2, 0.06 }, { -0.28, 0.06 } }, true) ink.fill(white, 0.35)
      -- the flame
      local sway = p.sway or 0
      local function spine(h) return function(v) return sway * sin(2.2 * v) * h / fh, 0.95 + h * v end end
      local function half(wd) return function(v) return wd * sin(pi * v ^ 0.5) ^ 0.85 end end
      local outer = ink.blade(spine(fh), 16, half(0.13), half(0.13))
      ink.smooth(outer, true) ink.fill(ink.accent(0.3), 0.85)
      if not ghost() then
        ink.smooth(outer, true) ink.clip()
        ink.in_accent(function() mottle(rng, -0.15, 0.95, 0.15, 0.95 + fh, 5, 0.1, 0.35, 0.75, 0) end)
        ink.unclip()
      end
      ink.smooth(ink.blade(spine(0.45 * fh), 12, half(0.065), half(0.065)), true) ink.fill(tone(0.82), 0.9)
    end }
  end,
}

-- a bulb blown at the end of a tube, and an ampoule drawn out to a point: what the theme
-- joins to its tubing. Their mouths have no rim, since a tube runs on from them.
FIG.bulb = {
  kind = "glass", w = 0, max = 0, r = { 0.3, 1.0 }, pick = contents(0.25, 0.6),
  build = (function(p)
    local prof = arc({}, 0, 0.5, 0.5, -90, 72, 16)
    prof[#prof][3] = 0.05
    prof[#prof + 1] = { 0.1, 1.02, 0.06 }
    prof[#prof + 1] = { 0.1, 1.16 }
    prof = rounded(prof)
    local g = { t = 0.034, body = { 0, 0.98 }, plain = true }
    g.walls = { turned(prof) }
    g.inside = g.walls[1]
    lights(g, prof, 0.15, 0.9)
    return g
  end),
}
FIG.ampoule = {
  kind = "glass", w = 0, max = 0, r = { 0.2, 0.8 }, pick = contents(0.3, 0.7),
  build = (function(p)
    local prof = {}
    for i = 0, 14 do
      local v = i / 14
      prof[#prof + 1] = { max(0.05, 0.27 * sin(pi * v ^ 0.62) ^ 0.9) * (i == 0 and 0 or 1), 0.86 * v }
    end
    prof[#prof + 1] = { 0.05, 1.0 }
    local g = { t = 0.036, body = { 0, 0.8 }, plain = true }
    g.walls = { turned(prof) }
    g.inside = g.walls[1]
    lights(g, prof, 0.12, 0.75)
    return g
  end),
}

for _, f in pairs(FIG) do
  if f.build then f.shape = vessel(f.build) end
  if f.shape then f.draw = in_disc(f.shape) end
end

-- the box a figure of glassware takes when it stands: its width over its height, and how
-- far its middle lies from the left of the box, as a part of the width
local function box(sh)
  local x0, x1, y0, y1 = huge, -huge, huge, -huge
  for _, pts in ipairs(sh.paths) do
    for _, q in ipairs(pts) do x0, x1, y0, y1 = min(x0, q[1]), max(x1, q[1]), min(y0, q[2]), max(y1, q[2]) end
  end
  return x0, x1, y0, y1
end
function M.aspect(name, p)
  local x0, x1, y0, y1 = box(FIG[name].shape(p))
  return (x1 - x0) / (y1 - y0)
end
-- a figure of glassware standing on the origin, H high, the middle of its box above it
function M.standing(name, rng, H, p)
  local sh = FIG[name].shape(p)
  local x0, x1, y0, y1 = box(sh)
  ink.push() ink.scale(H / (y1 - y0)) ink.translate(-(x0 + x1) / 2, -y0)
  sh.paint(rng)
  ink.pop()
end

-- A vessel joined to a tube: the middle of its mouth at the origin and its body along +y,
-- L long (a funnel is joined by its stem instead). It keeps its liquid however it is turned.
function M.joined(name, rng, L, p)
  local g = FIG[name].build(p)
  local jy, far = -huge, huge
  for _, w in ipairs(g.walls) do
    for _, q in ipairs(w) do jy, far = max(jy, q[2]), min(far, q[2]) end
  end
  ink.push()
  p.sealed = true
  if g.stem then
    ink.scale(L / (jy - far)) ink.translate(0, -far)
    glass(rng, g, p)
  else
    ink.rotate(180) ink.scale(L / (jy - far)) ink.translate(0, -jy)
    if g.under then g.under(rng) end
    glass(rng, g, p)
    if g.over then g.over(rng) end
  end
  ink.pop()
end
M.glass = glass

-- Glass tubing along a path, `width(u)` wide at the fraction u of its length: the walls in
-- the current layer and the bore half a layer above, so that where two tubes meet the bore
-- runs through from one into the other
function M.tube(pts, width, c, op)
  local wbp = width(0.5) * ink.unit() * ink.CM
  if wbp < 1.1 or #pts < 2 then
    ink.smooth(pts, false) ink.stroke(c or tone(0.14), max(0.2, wbp), op)
    return
  end
  ink.smooth(ink.ribbon(pts, width), true) ink.fill(c or tone(0.14), op or 0.95)
  local layer = ink.layer(0)
  ink.layer(layer + 0.5)
  local glass_wall = min(0.022, 0.3 * width(0.5))
  ink.smooth(ink.ribbon(pts, function(u) return max(0.01, width(u) - 2 * glass_wall) end), true) ink.fill(tone(0.93), op)
  ink.layer(layer)
end

-- ---------------------------------------------------------------- models
-- the elements of a model kit: the radius of the ball, and its tone in the ink or
-- (copper) in the accent
local EL = {
  H = { r = 0.25, t = 0.93 }, C = { r = 0.36, t = 0.2 }, N = { r = 0.35, t = 0.48 },
  O = { r = 0.34, t = 0.45, copper = true },
  Na = { r = 0.22, t = 0.45, copper = true }, Cl = { r = 0.38, t = 0.74 },
}

local function ball(rng, x, y, r, e)
  local function paint()
    ink.circle(x, y, r) ink.fill(tone(e.t))
    ink.circle(x, y, r) ink.clip()
    local big = r * ink.unit()                -- the ball's radius on the page, in cm
    if big > 0.3 and not ghost() then mottle(rng, x - r, y - r, x + r, y + r, 3, 0.45 * r, e.t - 0.12, e.t + 0.15, 0) end
    local lx, ly = light()
    if big > 0.12 then ink.circle(x + 0.28 * r * lx, y + 0.28 * r * ly, 0.72 * r) ink.fill(tone(min(0.98, e.t + 0.25)), 0.4) end
    ink.circle(x - 1.02 * r * lx, y - 1.02 * r * ly, r) ink.fill(tone(max(0.04, e.t - 0.25)), 0.25, true)
    ink.circle(x + 0.55 * r * lx, y + 0.55 * r * ly, 0.19 * r) ink.fill(white, 0.85)
    ink.unclip()
    ink.circle(x, y, r) ink.stroke(tone(0.06), lw(0.7), 0.75)
  end
  if e.copper then ink.in_accent(paint) else paint() end
end

-- k sticks side by side from one ball to the next (a single, double or triple bond)
local function stick(x0, y0, x1, y1, w, k)
  local dx, dy = x1 - x0, y1 - y0
  local L = sqrt(dx * dx + dy * dy)
  if L < 1e-6 then return end
  local nx, ny = -dy / L, dx / L
  for i = 1, k do
    local off = (i - (k + 1) / 2) * 2.3 * w
    local ax, ay, bx, by = x0 + nx * off, y0 + ny * off, x1 + nx * off, y1 + ny * off
    local q = { { ax + nx * w, ay + ny * w }, { bx + nx * w, by + ny * w }, { bx - nx * w, by - ny * w }, { ax - nx * w, ay - ny * w } }
    ink.poly(q, true) ink.fill(tone(0.86))
    ink.poly(q, true) ink.stroke(tone(0.1), lw(0.6), 0.8)
  end
end

-- yaw about y, then pitch about x (degrees); the viewer looks along -z
local function rotation(yaw, pitch)
  local ca, sa, cb, sb = cos(yaw * rad), sin(yaw * rad), cos(pitch * rad), sin(pitch * rad)
  return function(x, y, z)
    local x1, z1 = ca * x + sa * z, -sa * x + ca * z
    return x1, cb * y - sb * z1, sb * y + cb * z1
  end
end

-- A model: spec.atoms = { { element, x, y, z } }, spec.bonds = { { i, j, order } }. Turned,
-- then painted from the back to the front. A stick starts where it leaves its ball.
local function model(rng, R, spec, p)
  local rot = rotation(p.yaw or 0, p.pitch or 0)
  local cs, sn = cos((p.spin or 0) * rad), sin((p.spin or 0) * rad)
  local A, items = {}, {}
  local x0, x1, y0, y1 = huge, -huge, huge, -huge
  for i, a in ipairs(spec.atoms) do
    local e = EL[a[1]]
    local x, y, z = rot(a[2] * cs - a[3] * sn, a[2] * sn + a[3] * cs, a[4])
    A[i] = { x, y, z, e }
    x0, x1, y0, y1 = min(x0, x - e.r), max(x1, x + e.r), min(y0, y - e.r), max(y1, y + e.r)
    items[#items + 1] = { z = z, n = #items, atom = i }
  end
  for _, b in ipairs(spec.bonds) do
    items[#items + 1] = { z = (A[b[1]][3] + A[b[2]][3]) / 2 - 1e-4, n = #items, bond = b }
  end
  table.sort(items, function(a, b) if a.z ~= b.z then return a.z < b.z end return a.n < b.n end)
  local cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
  local rm = 0
  for _, a in ipairs(A) do rm = max(rm, sqrt((a[1] - cx) ^ 2 + (a[2] - cy) ^ 2) + a[4].r) end
  ink.push() ink.scale(0.97 * R / rm) ink.translate(-cx, -cy)
  for _, it in ipairs(items) do
    if it.atom then
      local a = A[it.atom]
      ball(rng.fork(), a[1], a[2], a[4].r, a[4])
    else
      local a, b = A[it.bond[1]], A[it.bond[2]]
      local dx, dy, dz = b[1] - a[1], b[2] - a[2], b[3] - a[3]
      local L = sqrt(dx * dx + dy * dy + dz * dz)
      local ka, kb = 0.85 * a[4].r / L, 0.85 * b[4].r / L
      stick(a[1] + dx * ka, a[2] + dy * ka, b[1] - dx * kb, b[2] - dy * kb, spec.stick or 0.065, it.bond[3] or 1)
    end
  end
  ink.pop()
end

-- the tetrahedral angle: its cosine is -1/3. TA and TB are the sine and cosine of its half,
-- the two steps of a zigzag chain; TS is its own sine
local TA, TB, TS = sqrt(2 / 3), sqrt(1 / 3), sqrt(8) / 3
local XH, XX = 0.8, 1.0                       -- a kit's sticks: to a hydrogen, and between the others

local MODELS = {}
MODELS.water = { yaw = { -40, 40 }, pitch = { 8, 28 },
  atoms = { { "O", 0, 0, 0 }, { "H", XH * TA, -XH * TB, 0 }, { "H", -XH * TA, -XH * TB, 0 } },
  bonds = { { 1, 2 }, { 1, 3 } } }
MODELS.carbondioxide = { yaw = { -40, 40 }, pitch = { 8, 28 },
  atoms = { { "C", 0, 0, 0 }, { "O", XX, 0, 0 }, { "O", -XX, 0, 0 } },
  bonds = { { 1, 2, 2 }, { 1, 3, 2 } } }
do
  -- three hydrogens below a center, the fourth place of the tetrahedron above it
  local function three(el)
    local atoms, bonds = { { el, 0, 0, 0 } }, {}
    for k = 0, 2 do
      atoms[#atoms + 1] = { "H", XH * TS * cos(120 * k * rad), -XH / 3, XH * TS * sin(120 * k * rad) }
      bonds[#bonds + 1] = { 1, #atoms }
    end
    return atoms, bonds
  end
  local a, b = three("N")
  MODELS.ammonia = { yaw = { 0, 360 }, pitch = { 14, 34 }, atoms = a, bonds = b }
  a, b = three("C")
  a[#a + 1] = { "H", 0, XH, 0 }
  b[#b + 1] = { 1, #a }
  MODELS.methane = { yaw = { 0, 360 }, pitch = { 14, 34 }, atoms = a, bonds = b }
end
do
  -- ethanol, staggered: the chain C-C-O zigzags in the plane z = 0
  local atoms = { { "C", -XX * TA, -XX * TB, 0 }, { "C", 0, 0, 0 }, { "O", XX * TA, -XX * TB, 0 },
    { "H", 0, XH * TB, XH * TA }, { "H", 0, XH * TB, -XH * TA }, { "H", XX * TA + XH * TA, -XX * TB + XH * TB, 0 } }
  local bonds = { { 1, 2 }, { 2, 3 }, { 2, 4 }, { 2, 5 }, { 3, 6 } }
  for k = 0, 2 do
    local c, s = TS * cos(120 * k * rad), TS * sin(120 * k * rad)
    atoms[#atoms + 1] = { "H", atoms[1][2] + XH * (-TA / 3 - TB * c), atoms[1][3] + XH * (-TB / 3 + TA * c), XH * s }
    bonds[#bonds + 1] = { 1, #atoms }
  end
  MODELS.ethanol = { yaw = { -35, 35 }, pitch = { 12, 30 }, atoms = atoms, bonds = bonds }
end
do
  -- benzene: a flat ring, every second bond double, as Kekulé drew it
  local atoms, bonds = {}, {}
  for k = 0, 5 do atoms[#atoms + 1] = { "C", XX * cos(60 * k * rad), XX * sin(60 * k * rad), 0 } end
  for k = 0, 5 do
    atoms[#atoms + 1] = { "H", (XX + XH) * cos(60 * k * rad), (XX + XH) * sin(60 * k * rad), 0 }
    bonds[#bonds + 1] = { k + 1, (k + 1) % 6 + 1, k % 2 == 0 and 2 or 1 }
    bonds[#bonds + 1] = { k + 1, k + 7 }
  end
  MODELS.benzene = { yaw = { -40, 40 }, pitch = { 20, 45 }, atoms = atoms, bonds = bonds }
end
do
  -- rock salt: sodium and chloride by turns along every edge of a cubic lattice
  local atoms, bonds, at = {}, {}, {}
  for i = -1, 1 do
    for j = -1, 1 do
      for k = -1, 1 do
        atoms[#atoms + 1] = { (i + j + k) % 2 == 0 and "Cl" or "Na", i, j, k }
        at[i * 9 + j * 3 + k] = #atoms
        for _, d in ipairs({ { 1, 0, 0 }, { 0, 1, 0 }, { 0, 0, 1 } }) do
          local n = at[(i - d[1]) * 9 + (j - d[2]) * 3 + (k - d[3])]
          if i - d[1] >= -1 and j - d[2] >= -1 and k - d[3] >= -1 and n then bonds[#bonds + 1] = { n, #atoms } end
        end
      end
    end
  end
  MODELS.salt = { yaw = { 18, 38 }, pitch = { 16, 28 }, stick = 0.035, atoms = atoms, bonds = bonds }
end

for _, name in ipairs({ "water", "carbondioxide", "ammonia", "methane", "ethanol", "benzene", "salt" }) do
  local spec = MODELS[name]
  FIG[name] = {
    kind = "model", w = 1.5, max = name == "salt" and 1 or 2, r = name == "salt" and { 0.7, 1.3 } or { 0.4, 1.1 },
    pick = function(L) return { yaw = L.range(spec.yaw[1], spec.yaw[2]), pitch = L.range(spec.pitch[1], spec.pitch[2]) } end,
    draw = function(rng, R, p) model(rng, R, spec, p) end,
  }
end

-- ---------------------------------------------------------------- ring molecules, lying flat
-- Larger molecules as a skeletal formula lays them out, every ring a regular polygon and
-- every bond one unit, with a ball on each atom. The hydrogens on carbon are left out, as a
-- skeletal formula leaves them, and those on oxygen are drawn. tools/chemcheck.lua holds
-- each one against the structure PubChem gives for it.
local function ring(atoms, el, n, cx, cy, r, a0)          -- n atoms on a circle, from angle a0 (degrees) on
  local first = #atoms + 1
  for k = 0, n - 1 do
    local a = (a0 + 360 * k / n) * rad
    atoms[#atoms + 1] = { type(el) == "table" and el[k + 1] or el, cx + r * cos(a), cy + r * sin(a), 0 }
  end
  return first
end
local function out(atoms, el, from, a, len)               -- one more atom, `len` from atom `from` along angle a
  atoms[#atoms + 1] = { el, atoms[from][2] + (len or XX) * cos(a * rad), atoms[from][3] + (len or XX) * sin(a * rad), 0 }
  return #atoms
end
local FLAT = {}
do
  -- naphthalene: two rings of six sharing an edge; atoms 1 and 6 are the shared ones
  local atoms = {}
  ring(atoms, "C", 6, 0, 0, XX, 30)                       -- 1..6 at 30, 90, ..., 330 degrees
  local c = sqrt(3) * XX
  for _, a in ipairs({ 90, 30, 330, 270 }) do atoms[#atoms + 1] = { "C", c + XX * cos(a * rad), XX * sin(a * rad), 0 } end   -- 7..10
  FLAT.naphthalene = { atoms = atoms, bonds = { { 1, 2 }, { 2, 3, 2 }, { 3, 4 }, { 4, 5, 2 }, { 5, 6 }, { 6, 1, 2 },
    { 1, 7 }, { 7, 8, 2 }, { 8, 9 }, { 9, 10, 2 }, { 10, 6 } } }
end
do
  -- caffeine: a ring of six (C4 N3 C2 N1 C6 C5, from 30 degrees on) and a ring of five on
  -- its edge C4-C5 (N7 C8 N9), an oxygen on C2 and on C6, a methyl group on N1, N3 and N7
  local atoms = {}
  ring(atoms, { "C", "N", "C", "N", "C", "C" }, 6, 0, 0, XX, 30)       -- 1 C4, 2 N3, 3 C2, 4 N1, 5 C6, 6 C5
  local r5 = XX / (2 * sin(36 * rad))                     -- a regular pentagon with sides of one unit
  local c5 = XX * cos(30 * rad) + r5 * cos(36 * rad)
  for k, a in ipairs({ 288, 0, 72 }) do atoms[#atoms + 1] = { k == 2 and "C" or "N", c5 + r5 * cos(a * rad), r5 * sin(a * rad), 0 } end   -- 7 N7, 8 C8, 9 N9
  local o2, m1, o6, m3 = out(atoms, "O", 3, 150), out(atoms, "C", 4, 210), out(atoms, "O", 5, 270), out(atoms, "C", 2, 90)
  local m7 = out(atoms, "C", 7, 288)
  FLAT.caffeine = { atoms = atoms, bonds = { { 1, 2 }, { 2, 3 }, { 3, 4 }, { 4, 5 }, { 5, 6 }, { 6, 1, 2 },
    { 6, 7 }, { 7, 8 }, { 8, 9, 2 }, { 9, 1 }, { 3, o2, 2 }, { 5, o6, 2 }, { 4, m1 }, { 2, m3 }, { 7, m7 } } }
end
do
  -- vanillin: on a benzene ring an aldehyde (C1), a methoxy group (C3) and a hydroxyl (C4)
  local atoms = {}
  ring(atoms, "C", 6, 0, 0, XX, 90)                       -- 1 C1 at 90 degrees, then C6, C5, C4 (270), C3, C2
  local cho = out(atoms, "C", 1, 90)
  local o1 = out(atoms, "O", cho, 30)
  local o3 = out(atoms, "O", 5, 330)
  local me = out(atoms, "C", o3, 30)
  local o4 = out(atoms, "O", 4, 270)
  local h4 = out(atoms, "H", o4, 210, XH)
  FLAT.vanillin = { atoms = atoms, bonds = { { 1, 2, 2 }, { 2, 3 }, { 3, 4, 2 }, { 4, 5 }, { 5, 6, 2 }, { 6, 1 },
    { 1, cho }, { cho, o1, 2 }, { 5, o3 }, { o3, me }, { 4, o4 }, { o4, h4 } } }
end
do
  -- aspirin: on a benzene ring a carboxyl group (C1) and beside it an acetyl ester (C2)
  local atoms = {}
  ring(atoms, "C", 6, 0, 0, XX, 90)                       -- 1 C1 at 90 degrees, ..., 6 C2 at 30
  local acid = out(atoms, "C", 1, 90)
  local oa = out(atoms, "O", acid, 150)
  local oh = out(atoms, "O", acid, 30)
  local h = out(atoms, "H", oh, 90, XH)
  local oe = out(atoms, "O", 6, 30)
  local ac = out(atoms, "C", oe, 330)
  local ok = out(atoms, "O", ac, 270)
  local me = out(atoms, "C", ac, 30)
  FLAT.aspirin = { atoms = atoms, bonds = { { 1, 2, 2 }, { 2, 3 }, { 3, 4, 2 }, { 4, 5 }, { 5, 6, 2 }, { 6, 1 },
    { 1, acid }, { acid, oa, 2 }, { acid, oh }, { oh, h }, { 6, oe }, { oe, ac }, { ac, ok, 2 }, { ac, me } } }
end
for _, name in ipairs({ "naphthalene", "caffeine", "vanillin", "aspirin" }) do
  local spec = FLAT[name]
  MODELS[name] = spec
  FIG[name] = {
    kind = "model", flat = true, w = 1.5, max = 1, r = { 0.6, 1.4 },
    pick = function(L) return { spin = L.sym(25) } end,
    draw = function(rng, R, p) model(rng, R, spec, p) end,
  }
end

-- ---------------------------------------------------------------- the atom
-- An atom as a school book draws it: the protons and neutrons as a cluster of balls, the
-- electrons as dots on tilted orbits, two in the inner shell and up to eight in the next,
-- two to an orbit. p.z is the element's number, 1 (hydrogen) to 10 (neon). The neutrons
-- are those of its most abundant isotope (NIST, Atomic Weights and Isotopic Compositions).
local NEUTRONS = { 0, 2, 4, 5, 6, 6, 7, 8, 10, 10 }
local PROTON, NEUTRON = { r = 1, t = 0.45, copper = true }, { r = 1, t = 0.55 }
FIG.atom = {
  kind = "model", w = 2.5, max = 3, r = { 0.45, 1.4 },
  pick = function(L) return { z = L.int(1, 10), turn = L.range(0, 180) } end,
  draw = function(rng, R, p)
    local z = max(1, min(10, math.floor(p.z or 1)))
    local nn = NEUTRONS[z]
    local outer = max(0, z - 2)
    local turn = p.turn or 0
    -- the orbits: the inner shell's, and one for every two electrons of the outer shell
    local orbits = { { a = (outer > 0 and 0.5 or 0.95) * R, b = (outer > 0 and 0.19 or 0.34) * R, tilt = turn + 62, n = min(2, z) } }
    local no = math.ceil(outer / 2)
    for k = 1, no do
      orbits[#orbits + 1] = { a = 0.95 * R, b = 0.36 * R, tilt = turn + 180 * (k - 1) / no, n = (k == no and outer % 2 == 1) and 1 or 2 }
    end
    for _, o in ipairs(orbits) do
      ink.push() ink.rotate(o.tilt)
      local e = arc({}, 0, 0, 1, 0, 360, 36)
      for i, q in ipairs(e) do e[i] = { q[1] * o.a, q[2] * o.b } end
      ink.poly(e, true) ink.stroke(tone(0.2), max(0.3, 0.75 * R * ink.unit()), 0.85)
      ink.pop()
    end
    -- the nucleus: balls packed on a spiral from the outside in, protons and neutrons mixed
    local n = z + nn
    local rc = (n <= 4 and 0.17 or 0.27) * R              -- the cluster's radius
    local rb = n == 1 and 0.12 * R or 1.2 * rc / sqrt(n)
    local kinds = {}
    for i = 1, n do kinds[i] = i <= z end
    for i = n, 2, -1 do local j = rng.int(1, i) kinds[i], kinds[j] = kinds[j], kinds[i] end
    for i = n, 1, -1 do
      local d, a = (n == 1) and 0 or (rc - 0.6 * rb) * sqrt((i - 0.6) / n), i * 137.5 * rad
      ball(rng.fork(), d * cos(a), d * sin(a), rb, kinds[i] and PROTON or NEUTRON)
    end
    -- the electrons
    for _, o in ipairs(orbits) do
      local t0 = rng.range(0, 360)
      for j = 1, o.n do
        local t, c, s = (t0 + 180 * (j - 1)) * rad, cos(o.tilt * rad), sin(o.tilt * rad)
        local x, y = o.a * cos(t), o.b * sin(t)
        ink.circle(x * c - y * s, x * s + y * c, 0.055 * R) ink.fill(tone(0.12))
      end
    end
  end,
}

-- ---------------------------------------------------------------- the fleuron
-- for the header: a flask in the accent, its delivery tube curling once and running out to
-- the right, where the head rule continues. Origin at the flask's mouth; returns the end
-- of the tube in page cm, as flora.hedera does.
function M.fleuron(rng, s, o)
  local c = (o and o.color) or ink.accent(0)
  ink.push() ink.scale(s)
  ink.push() ink.rotate(-24)
  local pts = { { -0.1, 0.02 }, { 0.1, 0.02 }, { 0.1, -0.32 }, { 0.3, -0.75 }, { 0.46, -1.1 }, { 0.42, -1.24 }, { 0, -1.26 },
    { -0.42, -1.24 }, { -0.46, -1.1 }, { -0.3, -0.75 }, { -0.1, -0.32 } }
  ink.smooth(pts, true, 0.55) ink.fill(c)
  -- the liquid's surface and a light, scratched out of the copper
  ink.moveto(-0.31, -0.82) ink.curveto(-0.12, -0.9, 0.12, -0.9, 0.31, -0.82)
  ink.moveto(-0.2, -1.08) ink.curveto(-0.14, -0.95, -0.1, -0.8, -0.03, -0.55)
  ink.stroke(ink.paper, 0.35)
  ink.pop()
  local stem = { { 0, 0 }, { 0.12, 0.28 }, { 0.38, 0.42 }, { 0.6, 0.3 }, { 0.52, 0.1 }, { 0.36, 0.2 }, { 0.48, 0.36 }, { 0.85, 0.36 }, { 1.4, 0.3 }, { 2.0, 0.28 } }
  flora.stem(stem, 0.05, 0.012, c)
  ink.circle(-0.25, 0.42, 0.04) ink.circle(0.95, 0.6, 0.035) ink.circle(0.7, -0.05, 0.03) ink.fill(c, 0.85)
  local rx, ry = ink.to_page(2.0, 0.28)
  ink.pop()
  return rx, ry
end

-- a fixed order, for a weighted choice (pairs() is not)
M.figures, M.models, M.level, M.arc, M.neutrons = FIG, MODELS, level, arc, NEUTRONS
M.figure_order = { "testtube", "beaker", "conical", "roundflask", "volumetric", "cylinder", "retort", "funnel", "burette",
  "bottle", "burner", "water", "carbondioxide", "ammonia", "methane", "ethanol", "benzene", "salt",
  "naphthalene", "caffeine", "vanillin", "aspirin", "atom" }

return M
