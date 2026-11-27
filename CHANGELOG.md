# Changelog

## 2026-11-27 — Arcane Broadcast and Purple Arcane

### New: Arcane Broadcast

771×741 / 505×484. A wizard's radio in a candlelit library. Under the stars sit
two baked labels, *Station Name* and *Now Playing*, with the live text beneath
each: the first skin here to use `SongTitle`, which shows the song on its own
line. The spectrum plays in gold across the crystal ball, and bitrate, time and
buffer each have a bar of the round panel. The station list fills the lower-left
panel, with the search box and the station count in the slots above it. The
render's rune discs are the buttons; their painted icons did not match
RadioSure's functions, so each key repaints its disc and draws its own glyph.

The background is a VisionFX render of a blank Nano Banana cabinet. Three
finishing passes are done in code: a rosewood grade on the wood with the carving
lifted, more colour and a soft glow on the crystals, and a standing quill
cropped and painted out.

### New: Purple Arcane

753×748 / 505×532. The same cabinet in Purple Heart wood and gold on a dark
ground. That render keeps Arcane Broadcast's layout to the pixel, so it reuses
the same generator with new art and larger type. The title is engraved gold
calligraphic script (Edwardian Script ITC) with glitter and a few twinkles, between two
Elder Futhark runes from Segoe UI Historic. The frame runs low enough for the
dragon to stand whole on the desk.

### Extras some setups use

Both skins ship `knob.txt`, the position of the brass knob, and Purple Arcane
ships `shape1.png` and `shape2.png`, outline masks that keep the cabinet, desk
and dragon. RadioSure itself ignores all three.

### Worth knowing if you build skins

- `SongTitle` works: it shows the current song on its own, while `RotatedInfo`
  keeps the station.
- The title plaque on these renders is taller than it looks: its open panel is
  rows 103..146. Measure the panel inside the rails, not the wood around them.
- Windows stretches RadioSure (it is not DPI-aware), which softens fine
  lettering. Keep glows tight and sharpen baked text at its final size.
- A dark-wall outline must protect the cabinet body: shadowed wood can be as dark
  as the wall, and a flood fill leaks straight into it.

## 2026-09-27 — Golden Aether

### New: Golden Aether

991×491 / 439×251. A golden cyberpunk boombox on a desk in a stone room, and
beside it a gold-framed glass panel that holds the station list. The radio's
own knobs and speakers are the controls, placed on the render as it really is
rather than on a tidy grid, because no two of its knobs are quite symmetrical.
A spare brass knob, copied from the one beside it, fills an empty slot as
Expand, since an empty socket reads as a missing button. The spectrum plays in
the radio's golden screen. The running time has its own dark window, painted
over a slot whose pale chrome drowned the text.

The radio and the room are two renders. `Build-GoldenAetherSkin.ps1` sets the
radio into the room, then cuts the glass panel at two plain pipes on its top
bar and stretches only those, so the list got wider while the gears and corner
medallions kept their shape. It builds from Mechanno.

### English Short: the status line shows just the time

`<Playing>` is now a single space, so while a station plays the status reads
`(04:28)` instead of `Playing (04:28)`. The other status messages are unchanged.

### Worth knowing if you build skins

- Make the list panel **wider than it is tall**. A tall panel starves the
  Country, Genre and Language columns, and widening it afterwards costs space
  everywhere else.
- There is no bold or font setting. `GlowColor` draws a coloured glow behind
  the text, which is not the same thing, and over art that is already backlit
  it looks doubled.
- A language string can be blanked with a single space. Do not leave it empty.
- Check the **collapsed** view of anything built from another skin. Readouts that
  the base hid there come back blank if their box is under about 15px tall, and
  on a grey bar if their background was never set. The Golden Aether build now
  fails on both.
## 2026-09-26 — Mechanno

### New: Mechanno

874×432 / 562×228. A radio a child built from a 1960s Meccano set: chipped
enamel, parts from two different sets, spare gears bolted on just because, and
pencil scribbles on the control plate. The background is a Nano Banana render;
the loose nuts and bolts it left in the bay are painted out in code, and the
station list sits in that bay.

The keys are new, not the Gramophone's. The five knobs carry a symbol stamped
into the cap, and a ring lights around a knob when you hover over it. Toggles
stay lit while they are on, as on the Deluxe: orange for playing, red for muted
or recording. The small keys are brass nuts, one on every other hole of the top
girder, with a drop shadow so they do not vanish into the yellow.
`Build-MechannoSkin.ps1` builds it from the Gramophone.

### Worth knowing if you build skins

- A plain amber glow disappears against a yellow panel. Use a deeper orange.
- RadioSure squeezes the volume thumb into its own proportions whatever shape
  the image is, so a square thumb comes out narrow.

## 2026-09-26 — Unicorn, stardust keys, and English Short

### New: Unicorn

716×553 / 292×373. A glitter unicorn over a rendered background; the jewels and
bells on its collar and the speech bubble are the controls, and the station list
sits in a magic-mirror board painted into the scene. `Build-UnicornSkin.ps1`
builds it from the Gramophone, so it reuses every key and setting that skin
already got right.

It started at 846×653 and was cut to 72% so it fits a 1080p screen at 150%
scaling — RadioSure is not DPI-aware, so Windows enlarges the whole window.
Text sizes are set on their own rather than shrinking with the art, so the
smaller window reads better, not worse.

### Changed: Gramophone

**If you installed it before today, replace the folder.** Hovering a key now
raises a ring of stardust around it, and pressing it bursts a dimmed swirl. The
small rune keys, which were hard to find, now light up on hover. Play and Mute
are re-centred on their gems in both window states; the collapsed ones were
about 24px too high.

### New: English Short

`Lang\English Short.lng` shortens `Stations found: 48351` to just the number,
for narrow skins. See the readme for where the language menu hides.

### Worth knowing if you build skins

An empty colour value — `<TextColor></TextColor>` — crashes RadioSure when the
skin loads. Worse, it has already saved that skin as the current one, so it then
crashes on every start. The fix is to close it and change `<Skin>` in
`RadioSure.xml` by hand. `Build-UnicornSkin.ps1` refuses to write any empty tag.

## 2026-09-01 — Hallows Eve fits a 1080 screen, and you can read it

Both Hallows Eve skins are re-cut. **If you installed them before today, replace
the folder** — the old ones ran off the bottom of a 1080-high screen.

### Fixed: the window was taller than the screen

The skins were authored at 430×780. On a display running at 150% scaling that
becomes 1170 physical pixels tall, against a screen only 1080 tall — and
RadioSure does not resize itself to fit, so the bottom of the cabinet simply fell
off, transport buttons included. It was fine at 100% scaling, which is why it got
missed.

Now **366×663** (994 physical at 150%), which clears the taskbar. Nothing was
redrawn — the artwork is authored at full size and resampled once at the end, so
every proportion is exactly as before.

`Build-HallowsEveSkin.ps1` takes a **`-Fit`** parameter for this, default `0.85`.
On a taller screen, `-Fit 1.0` gives you the original size back.

### Fixed: the now-playing line was too small

It was meant to be the one thing readable across the room and it wasn't. The text
box was claiming 19px of a 29px bar. Now it takes the bar's full height, and the
type goes from 12 to **17**.

### Fixed: "Stations found" was invisible

At size 7 you had to lean into the screen to see it. Now **11**, in a box grown
from 12 to 20px tall.

13 would be better still, and the box was set there first — but the label
RadioSure writes is `Stations found: NNNNN`, and at 13 the count truncated. The
filter strip only gives this control 112px and there is exactly **1 pixel** spare
to its right, so 11 is the ceiling without taking width off the filter input
beside it. Left as-is deliberately.

### Also

- Rounding in the fit pass is pinned to `AwayFromZero`, and `-Fit` is a `[double]`
  rather than a `[single]`. As float32, 0.85 stores fractionally *above* 0.85,
  which flipped any measurement landing exactly on a .5 midpoint — so two runs
  could disagree by a pixel. Rebuilds are reproducible now.
- Button art is untouched by the fit pass on purpose. RadioSure scales button
  images to their element rectangle, so the 256×256 sources stay sharp at any
  `-Fit` value. This is why the skins can be re-cut without redrawing anything.

### A note on the photo skin

The headstone photo was cropped at the authoring machine's screen size so the
skin would sit over the matching wallpaper and blend into it. Re-cutting to 85%
breaks that alignment — the skin no longer lines up with the wallpaper behind it.
That is a deliberate trade: fitting the screen and being usable beats the overlay
trick, and the wallpaper still ships for anyone who wants it.

### Also fixed: the script wrote to a folder that usually doesn't exist

`Build-HallowsEveSkin.ps1` defaulted `-OutDir` to `%LOCALAPPDATA%\RadioSure\Skins`.
RadioSure is portable and keeps its settings next to the executable, so on most
machines that folder is not there.

With no `-OutDir` it now writes `<SkinName>.rsn` **beside the script** — which is
where the built skins live in this repo, so a rebuild simply refreshes the
published copy — and prints where to copy it. To build straight into the player,
pass the path:

```powershell
.\Build-HallowsEveSkin.ps1 -OutDir "D:\RadioSure\Skins\Hallows Eve.rsn"
```
