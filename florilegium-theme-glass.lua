-- florilegium-theme-glass.lua -- a theme for florilegium: v1.3's plant blown in glass, an
-- apparatus that grows (florilegium-chemistry.lua draws the pieces).
-- Copyright (c) 2026 Kevin Raymond. MIT License: see LICENSE or florilegium.sty.
--
-- The garden's loop grows as it does for v1.3, and every primitive it calls is glassware:
--   stems      glass tubing, the bore running through where a branch leaves a stem
--   flowers    a flask standing upright on the page wherever its tube comes from (a
--              round-bottomed or conical flask, a volumetric flask); a lily is a funnel on
--              its stem, opening upward; a bell is a flask hanging from its mouth, a receiver
--   leaves     test tubes held mouth up, each fed by a delivery tube from the stem or
--              hanging from a side arm; leaflets and buds are ampoules, which are sealed
--              and so lie any way
--   sprays     a cyme is a serpentine coil, a sprig a tube with ampoules to both sides, an
--              umbel a fan of tubes each ending in a bulb; blossoms are small models of
--              molecules leaving the end of a tube; a tendril is a spiral of capillary
--   in autumn  a flower gone to seed is a cube of rock salt, and a falling petal a drop
--   visitors   a butterfly is benzene and a bee is water; the snail on a stem is a tap in
--              the accent, and the bird on its twig a retort, its neck where the beak was
-- A vessel joined to the tubing keeps its liquid, and the liquid lies level on the page.
-- The same figures by name for \florilegiumdraw (\florilegiumdraw{conical}{1.5}, the size
-- the radius of the figure's disc in cm). A table after the size sets what a figure
-- otherwise chooses for itself:
--   glassware  fill (0..1), tone (0..1, how dark the liquid is), copper (true: the liquid
--              in the accent), bubbles (how many), tilt (degrees; the liquid stays level)
--   burner     flame (its height, about 1), sway, tilt
--   models     yaw, pitch (degrees)
-- Use: \usepackage[grown,theme=glass]{florilegium}. theme=chemistry is the same glassware as
-- separate figures (florilegium-theme-chemistry.lua).

local ink = require("florilegium-ink")
local chem = require("florilegium-chemistry")
local M = {}
M.version = "2.1.0"                 -- the release; florilegium.lua checks that every file has the same

local sin, cos, pi, max, min = math.sin, math.cos, math.pi, math.max, math.min
local tone, white = ink.tone, ink.white
local rad = pi / 180
local FIG = chem.figures
local function lerp(a, b, t) return a + (b - a) * t end
local function ghost() return ink.get_lift() > 0.3 end

-- a figure of florilegium-chemistry.lua with the parameters it picks for itself, in its
-- disc (figure) or by its mouth (joined)
local function figure(name, rng, R, set)
  local p = FIG[name].pick(rng)
  for k, v in pairs(set or {}) do p[k] = v end
  FIG[name].draw(rng, R, p)
end
-- on a page the accent is kept for one vessel in six, so that it stays an accent
local COPPER = 0.16
local function grown(name, rng, R, set)
  set = set or {}
  set.copper = rng.chance(COPPER)
  figure(name, rng, R, set)
end
local function joined(name, rng, L, set)
  local p = FIG[name].pick(rng)
  p.copper = rng.chance(COPPER)
  for k, v in pairs(set or {}) do p[k] = v end
  chem.joined(name, rng, L, p)
end
-- upright on the page, whichever way the frame is turned. fn gets the angle (degrees, -180
-- to 180) by which the frame's own +y leaned from straight up, positive toward +x.
local function upright(fn)
  local phi = chem.level()
  local lean = (phi + 180) % 360 - 180
  ink.push() ink.rotate(phi) fn(lean) ink.pop()
end
local function clamp(v, a, b) return max(a, min(b, v)) end
local function tube(pts, w) chem.tube(pts, function() return w end) end

-- ---------------------------------------------------------------- stems
-- tubing: a stem's width in cm at its base and tip, as flora.stem takes it, made wide
-- enough for a bore to show
function M.stem(pts, w0, w1, c, op, tip)
  chem.tube(pts, function(t) return 0.055 + 1.15 * lerp(w0, w1, t) end, c, op)
end

-- a spiral of capillary, as flora.tendril lies
function M.tendril(rng, s)
  local pts = {}
  local turns = rng.range(1.5, 2.1)
  for i = 0, 44 do
    local t = i / 44
    local a = t * turns * 2 * pi
    local r = s * (1 - 0.9 * t) ^ 1.5
    pts[#pts + 1] = { r * cos(a) - s, r * sin(a) }
  end
  chem.tube(pts, function(t) return lerp(0.06, 0.04, t) end)
end

-- ---------------------------------------------------------------- flowers
local HEROES = { "roundflask", "roundflask", "conical", "conical", "volumetric" }
function M.flower(rng, s, o)
  local name = rng.pick(HEROES)
  upright(function() grown(name, rng, s, { bubbles = rng.int(1, 4) }) end)
end
-- a funnel on its stem. It opens upward on the page and leans no more than a funnel can
-- and keep what is in it, whichever way the stem arrives.
function M.lily(rng, s, o)
  upright(function(lean)
    ink.rotate(-clamp(lean, -20, 20))
    joined("funnel", rng, 1.1 * s)
  end)
end
-- a small model of a molecule
local SMALL = { "water", "water", "methane", "ammonia", "carbondioxide" }
function M.blossom(rng, r, o) figure(rng.pick(SMALL), rng, r) end
-- a bubble
function M.floret(rng, r, o)
  ink.circle(0, 0, r) ink.fill(tone(0.86), 0.5, true)
  ink.circle(0, 0, r) ink.stroke(tone(0.16), 0.3, 0.85)
  if not ghost() then ink.circle(-0.32 * r, 0.32 * r, 0.24 * r) ink.fill(white, 0.9) end
end
function M.rosette(rng, r, o)
  M.floret(rng, r)
  ink.push() ink.translate(1.25 * r, 0.9 * r) M.floret(rng, 0.45 * r) ink.pop()
end
-- an ampoule from its mouth along +y, s long
function M.bud(rng, s, o) joined("ampoule", rng, s) end
-- a receiver hanging from its mouth, s long: straight down on the page, as it would hang
local RECEIVERS = { "conical", "conical", "testtube", "bulb" }
function M.bell(rng, s, o)
  upright(function()
    ink.rotate(180 + rng.sym(6))
    joined(rng.pick(RECEIVERS), rng, s)
  end)
end
-- gone to seed: crystals
function M.seedhead(rng, r, o) figure("salt", rng, r) end
-- a falling drop, one unit long along +y (its point leads)
function M.petal(rng, o)
  local t = (o and o.tone) or 0.45
  local pts = { { 0, 1 }, { 0.2, 0.42 }, { 0.26, 0.2 }, { 0.14, 0.03 }, { 0, 0 }, { -0.14, 0.03 }, { -0.26, 0.2 }, { -0.2, 0.42 } }
  ink.smooth(pts, true, 0.8) ink.fill(tone(t), 0.9)
  ink.smooth(pts, true, 0.8) ink.stroke(tone(0.1), 0.3, 0.7)
  ink.circle(-0.09, 0.2, 0.05) ink.fill(white, 0.85)
end

-- ---------------------------------------------------------------- leaves
-- A test tube where a leaf would be, one unit long (its caller scales it), held as a test
-- tube is: mouth up, a little out of plumb. Where the leaf pointed up it stands in the
-- leaf's place, and a delivery tube rises from the stem beside it and turns over into its
-- mouth. Where the leaf pointed down it hangs from a short side arm.
function M.leaf(rng, o)
  upright(function(lean)
    local side = lean >= 0 and 1 or -1
    -- the growth kept room for a leaf along its own axis, so the tube reaches up or down
    -- only as far as that leaf would have: less, the flatter the leaf lay
    local reach = math.abs(cos(lean * rad))
    local mx, my, L, sway, arm
    if math.abs(lean) <= 90 then
      ink.rotate(-clamp(lean, -16, 16)) ink.scale(clamp(0.55 * reach + 0.36, 0.6, 1))
      mx, my, L, sway = side * 0.3, 0.9, 0.84, 0
      arm = { { 0, 0 }, { side * 0.1, 0.35 }, { side * 0.12, 0.8 }, { side * 0.2, 1.0 }, { side * 0.3, 0.91 } }
    else
      -- no longer than the room above the paper's lower edge, and left out where there is none
      mx, my, sway = side * 0.3, -0.03, side * rng.range(4, 14)
      local _, y = ink.to_page(mx, my)
      L = min(clamp(0.5 * reach + 0.22, 0.4, 0.85), (y - 0.35) / ink.unit())
      if L < 0.3 then return end
      arm = { { 0, 0 }, { side * 0.12, 0.07 }, { side * 0.25, 0.06 }, { side * 0.3, -0.04 } }
    end
    local layer = ink.layer(require("florilegium-grow").layers.stem)   -- with the stems, so the bore runs through
    tube(ink.catmull(arm, 5), 0.06 / ink.unit())   -- as wide as a thin stem, whatever the scale
    ink.layer(layer)
    ink.push() ink.translate(mx, my) ink.rotate(180 + sway)
    joined("testtube", rng, L, { fill = rng.range(0.45, 0.8) })
    ink.pop()
  end)
end
function M.leaflet(rng, o) joined("ampoule", rng, 1) end

-- ---------------------------------------------------------------- sprays
-- an ampoule at (x, y) along the angle a (degrees from +x), L long
local function ampoule(rng, x, y, a, L)
  ink.push() ink.translate(x, y) ink.rotate(a - 90) joined("ampoule", rng, L) ink.pop()
end
-- a serpentine coil from the origin along +y, L long, an ampoule at its end
function M.cyme(rng, L, o)
  local side = (o and o.side) or (rng.chance(0.5) and 1 or -1)
  local waves = rng.range(2.6, 3.4)
  local pts = {}
  for i = 0, 48 do
    local t = i / 48
    local amp = 0.2 * L * min(1, 5 * t) * (1 - 0.35 * t)
    pts[#pts + 1] = { side * amp * sin(2 * pi * waves * t), 0.78 * L * t }
  end
  tube(pts, max(0.055, 0.035 * L))
  local p, q = pts[#pts], pts[#pts - 1]
  ampoule(rng, p[1], p[2], math.atan(p[2] - q[2], p[1] - q[1]) / rad, 0.22 * L)
end
-- a tube from the origin along +y, L long, with ampoules to both sides and one at its end
function M.sprig(rng, L, o)
  local bend = rng.sym(0.12) * L
  local pts = {}
  for i = 0, 12 do
    local t = i / 12
    pts[#pts + 1] = { bend * t * t, 0.8 * L * t }
  end
  tube(pts, max(0.055, 0.03 * L))
  local side = rng.chance(0.5) and 1 or -1
  for k, t in ipairs({ 0.24, 0.42, 0.6, 0.78 }) do
    local i = 1 + math.floor(t * 12 + 0.5)
    side = -side
    ampoule(rng, pts[i][1], pts[i][2], 90 - side * rng.range(48, 64), L * lerp(0.26, 0.18, k / 4))
  end
  ampoule(rng, pts[#pts][1], pts[#pts][2], 90, 0.2 * L)
end
-- a fan of tubes from the origin, about R long, each ending in a bulb
function M.umbel(rng, R, o)
  local n = rng.int(4, 6)
  for k = 1, n do
    local a = 90 + (k - (n + 1) / 2) * (104 / n) + rng.sym(5)
    local L = R * rng.range(0.7, 0.9) * (1 - 0.12 * math.abs(a - 90) / 55)
    local ex, ey = L * cos(a * rad), L * sin(a * rad)
    tube(ink.sample(ink.bezier3(0, 0, ex * 0.15, ey * 0.5, ex * 0.6, ey * 0.95, ex, ey), 8), max(0.05, 0.035 * R))
    ink.push() ink.translate(ex, ey) ink.rotate(a - 90) joined("bulb", rng, 0.34 * R) ink.pop()
  end
end

-- ---------------------------------------------------------------- visitors
function M.butterfly(rng, s, o) figure("benzene", rng, 0.5 * s) end
function M.bee(rng, s, o) figure("water", rng, 0.42 * s) end
-- a tap on the stem: the stem runs along +y through the origin, the key lies toward +x
function M.snail(rng, s, o)
  ink.poly({ { -0.09 * s, -0.11 * s }, { 0.09 * s, -0.11 * s }, { 0.09 * s, 0.11 * s }, { -0.09 * s, 0.11 * s } }, true)
  ink.fill(tone(0.14), 0.95)
  local key = { { -0.16 * s, -0.05 * s }, { 0.42 * s, -0.05 * s }, { 0.42 * s, 0.05 * s }, { -0.16 * s, 0.05 * s } }
  ink.poly(key, true) ink.fill(ink.accent(0.08))
  ink.poly(key, true) ink.stroke(ink.accent(-0.45), 0.35, 0.8)
  local grip = chem.arc({}, 0, 0, 1, 0, 330, 11)
  for i, q in ipairs(grip) do grip[i] = { 0.5 * s + q[1] * 0.09 * s, q[2] * 0.2 * s } end
  ink.smooth(grip, true) ink.fill(ink.accent(0.08))
  ink.smooth(grip, true) ink.stroke(ink.accent(-0.45), 0.35, 0.8)
end
-- a retort on the twig at the origin, its neck toward o.facing (1 right, -1 left)
function M.bird(rng, s, o)
  local p = FIG.retort.pick(rng)
  local g = FIG.retort.build(p)
  local k = 0.27 * s / 0.5
  ink.push() ink.scale(((o and o.facing) or 1) * k, k) ink.translate(0, 0.5)
  chem.glass(rng, g, p)
  ink.pop()
end

M.flora = {
  hedera = chem.fleuron, stem = M.stem, tendril = M.tendril, leaf = M.leaf, leaflet = M.leaflet, petal = M.petal,
  flower = M.flower, lily = M.lily, blossom = M.blossom, floret = M.floret, rosette = M.rosette,
  bud = M.bud, bell = M.bell, seedhead = M.seedhead, cyme = M.cyme, sprig = M.sprig, umbel = M.umbel,
  butterfly = M.butterfly, bee = M.bee, snail = M.snail, bird = M.bird,
}
-- every figure by its own name too: \florilegiumdraw{conical}{1.5, {fill=0.4}}
for _, name in ipairs(chem.figure_order) do
  M.flora[name] = function(rng, R, o) figure(name, rng, R, o) end
end

-- the sprays florilegium-grow.lua draws on hairline stalks
function M.motifs(rows, F)
  local by = {}                     -- luacheck: ignore 241 (the rows are changed through it)
  for _, m in ipairs(rows) do by[m.name] = m end
  -- molecules leaving the end of the tube, with nothing to hold them
  by.blossoms.draw = function(rng, s)
    -- far enough apart that two of them are never read as one molecule
    local n = rng.int(2, 3)
    for k = 1, n do
      local a = ((k - (n + 1) / 2) * 54 + rng.sym(3)) * rad
      local d = s * rng.range(0.78, 0.84)
      ink.push() ink.translate(d * sin(a), d * cos(a)) F.blossom(rng, s * rng.range(0.27, 0.3)) ink.pop()
    end
  end
  -- ampoules on short tubes
  by.budding.draw = function(rng, s)
    local n = rng.int(2, 4)
    for k = 1, n do
      local a = (k - (n + 1) / 2) * 34 + rng.sym(10)
      local d = s * rng.range(0.4, 0.6)
      local x, y = d * sin(a * rad), d * cos(a * rad)
      tube({ { 0, 0 }, { x * 0.4, y * 0.55 }, { x, y } }, 0.055)
      ink.push() ink.translate(x, y) ink.rotate(-a) F.bud(rng, s * rng.range(0.45, 0.6)) ink.pop()
    end
  end
  -- a receiver, and a second on a side tube
  by.bells.draw = function(rng, s)
    F.bell(rng, s)
    tube({ { 0, 0 }, { 0.2 * s, 0.22 * s }, { 0.42 * s, 0.22 * s }, { 0.5 * s, 0.1 * s } }, 0.055)
    ink.push() ink.translate(0.5 * s, 0.1 * s) F.bell(rng, 0.75 * s) ink.pop()
  end
  return rows
end

return M
