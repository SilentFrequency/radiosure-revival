# Purple Arcane skin for RadioSure: the Arcane Broadcast cabinet in Purple Heart wood with gold trim,
# on a dark ground (VisionFX render, source\purple-arcane.png). The render keeps the Arcane Broadcast
# layout to the pixel, so this reuses that build: same controls, same knob, new art, larger type.
param([string]$SaveComposite = '')
$args2 = @{
    Art = "$PSScriptRoot\source\purple-arcane.png"; SkinName = 'Purple Arcane'; Quill = 'none'
    # larger type than the warm skin: the station and song lines, the Aether readouts, the count and the baked captions
    StationSize = 22; SongSize = 22; ReadoutSize = 15; CountSize = 18
    LabelSize = 19; HeaderSize = 15; CaptionSize = 13; LegendSize = 13
    # title plaque from the Nano Banana font sheet: engraved gold calligraphic script with glitter and twinkles, runes at the ends
    TitleFont = 'Edwardian Script ITC'; TitleSize = 34; TitleWeight = 1.3; TitleEnds = 'rune'; TitleSharpen = 0.9
    # the wood pass is tuned for brown timber, so it stays neutral here; the crystals get a lighter touch
    WoodSat = 1.0; WoodHue = 0; WoodContrast = 1.0; WoodGain = 1.0; Carve = 0
    CrystalSat = 1.15; CrystalPop = 1.1; CrystalGlow = 0.25
    # cut the window to the cabinet, desk and dragon where Shaper.ps1 runs; elsewhere it stays a rectangle on black
    Shape = $true
    # the dragon's feet and tail reach row ~935: frame down to 948 so it stands whole, take the slack off the empty top,
    # and scale 0.84 so the window stays inside a 1440p screen at 175% (about 770 tall available)
    CropTop = 58; CropBottom = 948; CropCBottom = 948; Scale = 0.84
    SaveComposite = $SaveComposite
}
& "$PSScriptRoot\Build-ArcaneBroadcastSkin.ps1" @args2
