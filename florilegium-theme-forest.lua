-- florilegium-theme-forest.lua -- a forest in the margin: rows of old oaks, the far ones small and pale.
-- Copyright (c) 2026 Kevin Raymond, Ilse Funkhouser. MIT License: see LICENSE or florilegium.sty.
--
-- A composition of its own (page(g, grow)), drawn with florilegium-theme-oak.lua's trees
-- (M.forest). The margin column holds the forest: a big oak in front, two rows behind it set
-- higher, smaller and paler. Each tree grows around the text block and the header (keep-outs:
-- its crown may reach toward the text and stops at it). On the last page, where the text
-- leaves room below it, a second, lower forest grows there too.
--
-- The trees are in the document's ink (bark and leaves alike); autumn turns the leaves
-- (option aging: g.age < 0.3 spring, >= 0.7 autumn). density thins the rows: two below 0.6,
-- one below 0.3. Animation: every tree is one event, the far rows first.
-- Tags and rng streams: the forest draws from ink.rng(seed * 7919 + 17) only.

local ink = require("florilegium-ink")
local oak = require("florilegium-theme-oak")
local M = {}
M.version = "1.3"                 -- the release; florilegium.lua checks that every file has the same

local max, min, floor = math.max, math.min, math.floor

local function season_of(age)
  if not age then return "summer" end
  if age < 0.3 then return "spring" end
  if age >= 0.7 then return "autumn" end
  return "summer"
end

function M.page(g, grow)
  local rng = ink.rng(g.seed * 7919 + 17)
  local layout = rng.fork()
  ink.set_transform(ink.page_transform(g.mirror and g.pw))
  local D = g.density or 1
  local anim = g.anim
  if anim then ink.record(true) end
  local ramp = ink.get_ramp()                    -- the oak may set its own bark color: put ours back after
  local season = season_of(g.age)
  local rows = D >= 0.6 and 3 or D >= 0.3 and 2 or 1

  -- what the trees keep out of: the text block, a little outside it, and the header over it
  local keep = {
    { g.colright + 0.15, g.ybot - 0.25, g.pw + 5, g.ytop + 0.25 },
    { g.colright + 0.15, g.ytop, g.pw + 5, g.headrule + 0.45 },
  }
  local spill = g.spill == 1 and (g.spilly - 0.8) - (g.ybot + 0.6) > 3
  if spill then keep[1][2] = g.spilly - 0.5 end

  -- animation: each tree (and each row's meadow) is one event, from the back: it appears whole
  local events = {}
  local function before()
    if not anim then return end
    local e = { t0 = 0.3 + 0.45 * #events, dur = 0.4 }
    events[#events + 1] = e
    ink.tag({ e, 0 })
  end

  local stats = { trees = 0 }
  local function forest(x0, w, h, nrows, ntrees, ground_keep)
    local o_ = {
      x0 = x0, w = w, h = h, rows = nrows, trees = ntrees, density = 1,
      season = season, ink = "blue", keepouts = ground_keep, extras = g.visitors ~= false,
      haze = 0.6, clip = { -5, x0 + w },
    }
    o_.before = before
    local r = oak.forest(rng, o_)
    stats.trees = stats.trees + r.trees
  end
  forest(0, g.colright + 0.15, g.ph - 0.4, rows, 1, keep)
  if spill and D >= 0.3 then
    -- under the text: a strip of its own, lower, the trees in it no taller than the room
    local x0 = g.colright + 0.2
    local w = g.textright - x0 + 0.4
    local h = g.spilly - 0.5
    local n = max(1, floor((w / 7) * D + 0.5))
    forest(x0, w, h, max(1, rows - 1), n, { keep[1], keep[2] })
  end
  ink.use_ramp(ramp)
  if texio then texio.write_nl(string.format("florilegium: a forest of %d oaks", stats.trees)) end
  if anim then
    local total = 0
    for _, e in ipairs(events) do total = max(total, e.t0 + e.dur) end
    return { rec = ink.take_recording(), total = max(total, 0.5), stats = stats }
  end
  ink.flush()
  return { stats = stats }
end

-- the trees on their own too: \florilegiumdraw{oak}{1}
M.flora = {
  oak = function(rng, s, o)
    o = o or {}
    ink.push() ink.scale(s or 1)
    oak.tree(rng, { w = o.w or 8, h = o.h or 10, ground = 0, season = o.season, ink = "blue", cats = 0, eyes = 0, swing = false, heart = false })
    ink.pop()
  end,
}

return M
