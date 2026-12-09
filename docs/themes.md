# Themes

![seed 6 as the species garden, geometric, math and shells](../gallery/themes.png)

*Seed 6 four times: the species garden, with `theme=geometric`, with `theme=math` and with `theme=shells`.*

```latex
\usepackage[grown,theme=geometric]{florilegium}   % or math, shells, chemistry, glass; the whole document
\florilegiumtheme{math}                            % or from the page this stands on
```

The growth loop never knew what it was drawing. It reads a table of motifs (the size of the
disc each one takes, a weight, a function that draws it) and calls every primitive by name. A
theme is one Lua file, `florilegium-theme-<name>.lua`, that replaces some of those primitives
and may add rows to the table, or brings a composition of its own. The geometric theme grows
v1.3's garden, with its hand-designed kinds, and draws it in its own way; the species belong to
the unthemed margin. The glass theme grows v1.3's garden too. The math, shells and chemistry
themes lay out the whole page themselves.

## Geometric

`theme=geometric` is v1.3's plant cut from flat shapes (`florilegium-theme-geometric.lua`). It
grows by v1.3's loop from v1.3's motifs, so the plant is v1.3's and the drawing is new; the
crystals among them take some of the room, so a seed's layout is not quite v1.3's. The stems
run straight between their nodes, the leaves are kites and toothed polygons folded into a light
and a dark facet with straight white veins, the flowers are rosettes of rhombi or layered star
polygons, the tendrils square spirals, the bird and the butterfly low-poly. The colors are flat
tones of the ink, with no wash, and crystals (Platonic solids, flat-shaded like cut stones) grow
among the flowers. A page's margin is about a tenth of the size of a v1.3 page's in the PDF, and a
sixteenth of a species page's (`florilegium-grow.tex`, measured 2026-11-05).

<img src="../gallery/geometric.png" alt="a page with the geometric theme" width="500">

![the primitives of the geometric theme](../gallery/specimen-geometric.png)

## Math

`theme=math` is no plant at all (`florilegium-theme-math.lua`, drawing from
`florilegium-figures.lua`). Mathematics cascades down the margin and across the bottom of the
page, overlapping a little so it blends. A large figure sits in the corner where the column
meets the bottom: an Apollonian gasket, a deep Koch snowflake, Vogel's disc, a polyhedron. Down
the column run one or two *families*, figures that change as they go, joined by small copper
arrows. The Koch snowflake gains a level, a polygon gains sides on its way to the circle, the
cube truncates into the octahedron, chords k → mk mod n turn from a cardioid into a nephroid,
and Vogel's disc packs evenly only at the golden angle.

Equations that hold (e^{iπ} + 1 = 0, V − E + F = 2, ...) run along the bottom and under the
text on the last page. Everything else, largest hole first, is figures (Platonic solids,
knots, Hilbert curves, Lissajous curves, hypotrochoids, Maurer roses, the Petersen graph, ...),
letters, numerals and symbols set by TeX at many sizes and a slight tilt, and dots. It fills
whatever space the page leaves, like the garden; `density` sets how much there is.

<img src="../gallery/math.png" alt="a page with the math theme" width="500">

## Shells

`theme=shells` is no plant either (`florilegium-theme-shells.lua`). The margin is a strip of the
shore seen from above. Strands of wrack lie from a pebble in the corner up the column and along
the foot of the page. Each is a flat strap with a midrib that forks as it goes, with air bladders
in pairs and swollen tips, the way bladderwrack grows, and the shells lie among them.

Every shell is sampled from a genome, as a plant is, and drawn from it by
`florilegium-shell.lua`: an ammonite or a nautilus, a scallop, cockle, mussel, clam or oyster, a
whelk, turret shell, topshell or cowrie. The document's cabinet of four, the same four that lie on
the ground on some of the species garden's pages, lies lowest, the largest nearest the corner, so
a reader sees the same collection on every page. Then the page draws five kinds of its own and
lays them where there is room, largest hole first and those near the wrack first, as the
garden's flowers grow from its stems. They are large toward the corner and small up the column
and along the foot, they overlap a little, and now and then one is tucked half under its
neighbors. Which kind goes where follows how large it grows, and a kind gets rarer the more of
it there is. A tuft of fine weed in the accent, sometimes one or two more in the ink, and grit
and broken shell along the bottom finish the page. Each shell casts a soft shadow to its lower right. On a
mirrored page the shells are drawn the right way round, since a whelk's coil has a hand.

A small copper scallop stands beside each heading (option `sections`) and starts the head rule,
and `\florilegiumbloom[whelk]` lays a shell of that kind, or of a group (`planispiral`,
`bivalve`, `gastropod`). The theme has no seasons and no visitors; `density` thins it down to a
single strand and a few shells at `0.05`.

<img src="../gallery/shells.png" alt="a page with the shells theme" width="500">

## Chemistry

`theme=chemistry` is the laboratory (`florilegium-theme-chemistry.lua`, drawing from
`florilegium-chemistry.lua`). Glassware, models of molecules and atoms stand as separate figures
with paper around each, laid out as the math theme lays out its figures. A large figure sits in
the corner where the column meets the bottom: a flask, a retort, a cube of rock salt, caffeine.
Down the column run one or two series toward that corner, each figure larger than the one
before: the atoms in the order of their numbers, or one vessel filling up. No arrow joins them,
since an arrow between two substances says that one becomes the other. Along the bottom,
glassware stands in a row on a shelf, a hairline in the accent. Everything else, largest hole
first, is more of the figures and a few bubbles, small ones below larger ones, since bubbles
merge as they rise.

The glassware is a test tube, a beaker, a conical, a round-bottomed and a volumetric flask, a
graduated cylinder, a retort, a funnel, a burette, a reagent bottle and a burner. It stands
upright, the liquid lies level, and on a mirrored page it is drawn the right way round. The
models are water, ammonia, methane, carbon dioxide, ethanol, benzene and a cube of rock salt as
balls and sticks, and naphthalene, caffeine, vanillin and aspirin lying flat. The angles and
lengths are a model kit's, so a model shows how the atoms are joined and not measured distances.
A kit's colors are read in two inks: carbon dark, hydrogen pale, nitrogen in the ink, oxygen in
the accent. An atom is one of the first ten elements as a school book draws it: its electrons are
dots on tilted orbits, two in the inner shell and up to eight in the next, two to an orbit, and
its nucleus has the neutrons of the most abundant isotope.
`tools/chemcheck.lua` checks every model against the formula and the SMILES PubChem records for
it, and the atoms against NIST's isotopic compositions.

A small copper atom stands beside each heading (option `sections`), and a flask in the accent
starts the head rule. `\florilegiumbloom[retort]` stands a figure of that name beside its line,
and `\florilegiumdraw{conical}{1.5}` draws one in a TikZ picture (`specimen-chemistry.tex`
shows them all, with the keys each takes). The theme has no seasons and no visitors; `density`
sets how many figures there are, down to the corner figure and a few others at `0.05`. Nothing
on the page is set by TeX, so `florilegium-svg.lua` draws all of it.

<img src="../gallery/chemistry.png" alt="a page with the chemistry theme" width="500">

## Glass

`theme=glass` is v1.3's plant blown in glass (`florilegium-theme-glass.lua`, with the same
glassware from `florilegium-chemistry.lua`). The garden's loop grows as it does for v1.3, and
every primitive it calls is a piece of apparatus. The stems are glass tubing. A flower is a
flask standing upright wherever its tube comes from, a lily a funnel, a bell a flask hanging
from its mouth. The leaves are test tubes held mouth up, leaflets and buds are sealed ampoules,
a cyme is a serpentine coil and a tendril a spiral of capillary. In autumn a flower gone to
seed is a cube of rock salt and a falling petal a drop. The visitors are models and fittings: a
butterfly is benzene, a bee is water, the snail on a stem is a tap in the accent and the bird on
its twig a retort. A vessel joined to the tubing keeps its liquid, and the liquid lies level on
the page.

<img src="../gallery/glass.png" alt="a page with the glass theme" width="500">

## Writing a theme

A theme returns its primitives by name, with the same arguments and frame as the ones they
replace (`flower(rng, s)` centered on its origin, `sprig(rng, L)` from its base along +y,
`leaf(rng, o)` one unit long along +y, scaled by its caller, ...), and a function that may
reweight the motif rows and add new ones:

```lua
-- florilegium-theme-<name>.lua
return {
  flora = { flower = function(rng, s) ... end, leaf = function(rng, o) ... end },
  motifs = function(rows, F) ... return rows end,
}
```

A theme with `page = function(g, grow)` gets the whole page instead and lays it out itself, as
`florilegium-theme-math.lua`, `florilegium-theme-shells.lua` and `florilegium-theme-chemistry.lua` do. `florilegium-theme-geometric.lua` is the example to start
from, and [CLAUDE.md](../CLAUDE.md) lists the rules a theme has to keep (the animation's,
mirrored pages', density's).
