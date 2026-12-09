-- Check the molecule models of florilegium-chemistry.lua against their sources: each model's
-- atoms and bonds must be the molecule PubChem records under that name.
--   - every atom has its valence (C 4, N 3, O 2, H 1); a flat model leaves the hydrogens
--     on carbon out, and they are counted from what the carbon's bonds leave open;
--   - the formula is PubChem's;
--   - the atoms other than hydrogen are joined as PubChem's SMILES joins them (the same
--     graph, element for element; a ring's double bonds may sit the other way round);
--   - no two atoms lie on top of each other, and a flat model's bonds are one unit long;
--   - the cube of rock salt joins only sodium to chloride, and an atom has the neutrons of
--     its most abundant isotope.
-- It ends by breaking a model on purpose and seeing the check fail. Runs without TeX:
--   texlua tools/chemcheck.lua      (or: tools/in-docker texlua tools/chemcheck.lua)
-- Copyright (c) 2026 Kevin Raymond. MIT License: see LICENSE or florilegium.sty.
tex = { sprint = function() end }
luatexbase = { registernumber = function() return 0 end }
node = { new = function() return {} end, write = function() end }
package.path = "./?.lua;" .. package.path
local chem = require("florilegium-chemistry")

-- PubChem (pubchem.ncbi.nlm.nih.gov), PUG REST, the properties MolecularFormula and SMILES
-- of the compound of that name, read on 2026-11-28
local SOURCES = {
  water         = { cid = 962,  formula = "H2O",      smiles = "O" },
  ammonia       = { cid = 222,  formula = "H3N",      smiles = "N" },
  methane       = { cid = 297,  formula = "CH4",      smiles = "C" },
  carbondioxide = { cid = 280,  formula = "CO2",      smiles = "C(=O)=O" },
  ethanol       = { cid = 702,  formula = "C2H6O",    smiles = "CCO" },
  benzene       = { cid = 241,  formula = "C6H6",     smiles = "C1=CC=CC=C1" },
  naphthalene   = { cid = 931,  formula = "C10H8",    smiles = "C1=CC=C2C=CC=CC2=C1" },
  caffeine      = { cid = 2519, formula = "C8H10N4O2", smiles = "CN1C=NC2=C1C(=O)N(C(=O)N2C)C" },
  vanillin      = { cid = 1183, formula = "C8H8O3",   smiles = "COC1=C(C=CC(=C1)C=O)O" },
  aspirin       = { cid = 2244, formula = "C9H8O4",   smiles = "CC(=O)OC1=CC=CC=C1C(=O)O" },
}
local ORDER = { "water", "ammonia", "methane", "carbondioxide", "ethanol", "benzene", "naphthalene", "caffeine", "vanillin", "aspirin" }
-- NIST, Atomic Weights and Isotopic Compositions (physics.nist.gov/Compositions), read on
-- 2026-11-28: the mass number of the most abundant isotope of the elements 1 to 10
local MASS = { 1, 4, 7, 9, 11, 12, 14, 16, 19, 20 }
local VALENCE = { C = 4, N = 3, O = 2, H = 1 }

-- a SMILES of single letters C, N, O, the bonds = and #, branches and ring closures 1-9:
-- the atoms other than hydrogen and which is joined to which
local function parse(smiles)
  local atoms, adj, stack, rings, prev = {}, {}, {}, {}, nil
  for ch in smiles:gmatch(".") do
    if ch:match("[CNO]") then
      atoms[#atoms + 1] = ch
      adj[#atoms] = {}
      if prev then adj[prev][#atoms], adj[#atoms][prev] = true, true end
      prev = #atoms
    elseif ch == "(" then stack[#stack + 1] = prev
    elseif ch == ")" then prev = table.remove(stack)
    elseif ch:match("%d") then
      if rings[ch] then adj[prev][rings[ch]], adj[rings[ch]][prev] = true, true rings[ch] = nil else rings[ch] = prev end
    elseif ch ~= "=" and ch ~= "#" then error("chemcheck: cannot read '" .. ch .. "' in " .. smiles) end
  end
  return atoms, adj
end

-- are two graphs the same, element for element? (backtracking; these have at most 14 atoms)
local function same(ea, aa, eb, ab)
  if #ea ~= #eb then return false end
  local function degree(adj, i) local n = 0 for _ in pairs(adj[i]) do n = n + 1 end return n end
  local map, used = {}, {}
  local function try(i)
    if i > #ea then return true end
    for j = 1, #eb do
      if not used[j] and ea[i] == eb[j] and degree(aa, i) == degree(ab, j) then
        local ok = true
        for k in pairs(aa[i]) do
          if map[k] and not ab[j][map[k]] then ok = false break end
        end
        if ok then
          map[i], used[j] = j, true
          if try(i + 1) then return true end
          map[i], used[j] = nil, nil
        end
      end
    end
    return false
  end
  return try(1)
end

-- what is wrong with a model, as a list of sentences (empty: nothing)
local function check(name, spec, src, flat)
  local wrong = {}
  local function bad(...) wrong[#wrong + 1] = name .. ": " .. string.format(...) end
  local n = #spec.atoms
  local order = {}
  for i = 1, n do order[i] = 0 end
  for _, b in ipairs(spec.bonds) do
    local i, j, o = b[1], b[2], b[3] or 1
    order[i], order[j] = order[i] + o, order[j] + o
    local a, c = spec.atoms[i], spec.atoms[j]
    local d = math.sqrt((a[2] - c[2]) ^ 2 + (a[3] - c[3]) ^ 2 + (a[4] - c[4]) ^ 2)
    if flat and a[1] ~= "H" and c[1] ~= "H" and math.abs(d - 1) > 1e-6 then bad("the bond %d-%d is %.3f long, not 1", i, j, d) end
  end
  local count = { C = 0, H = 0, N = 0, O = 0 }
  for i, a in ipairs(spec.atoms) do
    local el = a[1]
    if not VALENCE[el] then bad("atom %d is %s", i, el) return wrong end
    count[el] = count[el] + 1
    local open = VALENCE[el] - order[i]
    if flat and el == "C" and open >= 0 then count.H = count.H + open       -- the hydrogens left out
    elseif open ~= 0 then bad("atom %d (%s) has %d bonds, not %d", i, el, order[i], VALENCE[el]) end
    for j = i + 1, n do
      local c = spec.atoms[j]
      local d = math.sqrt((a[2] - c[2]) ^ 2 + (a[3] - c[3]) ^ 2 + (a[4] - c[4]) ^ 2)
      if d < 0.7 then bad("atoms %d and %d are %.2f apart", i, j, d) end
    end
  end
  -- the formula as PubChem writes it: carbon, hydrogen, then the rest by letter
  local f = ""
  for _, el in ipairs(count.C > 0 and { "C", "H", "N", "O" } or { "H", "N", "O" }) do
    if count[el] > 0 then f = f .. el .. (count[el] > 1 and count[el] or "") end
  end
  if f ~= src.formula then bad("the formula is %s, PubChem's (CID %d) is %s", f, src.cid, src.formula) end
  -- the atoms other than hydrogen, and their bonds
  local heavy, el, adj = {}, {}, {}
  for i, a in ipairs(spec.atoms) do
    if a[1] ~= "H" then el[#el + 1] = a[1] heavy[i] = #el adj[#el] = {} end
  end
  for _, b in ipairs(spec.bonds) do
    local i, j = heavy[b[1]], heavy[b[2]]
    if i and j then adj[i][j], adj[j][i] = true, true end
  end
  local se, sa = parse(src.smiles)
  if not same(el, adj, se, sa) then bad("its atoms are not joined as %s (CID %d)", src.smiles, src.cid) end
  return wrong
end

local failed = 0
for _, name in ipairs(ORDER) do
  local spec = chem.models[name]
  local wrong = spec and check(name, spec, SOURCES[name], chem.figures[name].flat) or { name .. ": no such model" }
  for _, w in ipairs(wrong) do print("FAIL  " .. w) end
  if #wrong == 0 then print(string.format("ok    %-14s %-10s CID %d", name, SOURCES[name].formula, SOURCES[name].cid)) else failed = failed + 1 end
end

-- rock salt: a cube of 27, every bond from a sodium to a chloride
do
  local spec, ok = chem.models.salt, true
  if #spec.atoms ~= 27 or #spec.bonds ~= 54 then ok = false end
  for _, b in ipairs(spec.bonds) do
    local a, c = spec.atoms[b[1]][1], spec.atoms[b[2]][1]
    if not ((a == "Na" and c == "Cl") or (a == "Cl" and c == "Na")) then ok = false end
  end
  print((ok and "ok    " or "FAIL  ") .. "salt           27 ions, 54 bonds, each from Na to Cl")
  if not ok then failed = failed + 1 end
end

-- the atom: as many neutrons as the most abundant isotope has
do
  local ok = true
  for z = 1, 10 do
    if chem.neutrons[z] ~= MASS[z] - z then ok = false print(string.format("FAIL  atom %d: %s neutrons, NIST's most abundant isotope has %d", z, tostring(chem.neutrons[z]), MASS[z] - z)) end
  end
  if ok then print("ok    atom           the neutrons of elements 1 to 10") else failed = failed + 1 end
end

-- the check itself: a caffeine with one nitrogen turned into carbon, and an aspirin with
-- its ester on the wrong carbon, must both fail
do
  local function copy(spec)
    local c = { atoms = {}, bonds = {} }
    for i, a in ipairs(spec.atoms) do c.atoms[i] = { a[1], a[2], a[3], a[4] } end
    for i, b in ipairs(spec.bonds) do c.bonds[i] = { b[1], b[2], b[3] } end
    return c
  end
  local caffeine = copy(chem.models.caffeine)
  for _, a in ipairs(caffeine.atoms) do if a[1] == "N" then a[1] = "C" break end end
  local aspirin = copy(chem.models.aspirin)
  for _, b in ipairs(aspirin.bonds) do
    if aspirin.atoms[b[2]][1] == "O" and b[1] == 6 then b[1] = 4 break end   -- the ester moved from C2 to C4
  end
  local a, b = #check("caffeine", caffeine, SOURCES.caffeine, true), #check("aspirin", aspirin, SOURCES.aspirin, true)
  if a > 0 and b > 0 then print("ok    a broken caffeine and a broken aspirin fail the check")
  else print("FAIL  the check passes a broken model") failed = failed + 1 end
end

if failed > 0 then print(failed .. " failed") os.exit(1) end
print("all models are what their sources say")
