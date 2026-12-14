-- ref_page.lua -- the repo's florilegium page, for comparing the port's pictures with it.
--   lua5.4 ref_page.lua <repo-dir> <out.svg> key=value ...
local refdir, out = arg[1], arg[2]
package.path = refdir .. "/?.lua;" .. package.path

local o = { head = false }
for i = 3, #arg do
  local k, v = arg[i]:match("^([%w_]+)=(.*)$")
  if v == "true" then v = true elseif v == "false" then v = false end
  o[k] = v
end
if o.paper and type(o.paper) == "string" then
  local w, h = o.paper:match("^(%d+%.?%d*)x(%d+%.?%d*)$")
  if w then o.paper = { w .. "mm", h .. "mm" } end
end
local svg = require("florilegium-svg")
local s = svg.page(o)
local f = assert(io.open(out, "w"))
f:write(s)
f:close()
