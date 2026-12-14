Art assets
==========

Drop the real sprite PNGs in this folder and they are picked up automatically:
the Xcode project copies `Motherload/Art` into `Motherload.app` as a folder
reference, so no code change or project regeneration is needed.

Naming, as looked up by `PixelArtFactory.bundledImage(_:)`:

  pod.png            24x24   the mining pod
  boss.png           32x32   Mr. Natas' final guardian
  dirt.png           16x16   plain dirt tile
  hardrock.png       16x16   hard rock tile
  boulder.png        16x16   undrillable boulder
  gas.png            16x16   gas pocket
  lava.png           16x16   lava pocket
  bedrock.png        16x16   bedrock floor
  ore_ironium.png    ...     one per ore, see the names below
  building_fuelStation.png   32x32 surface buildings
  building_mineralProcessor.png
  building_junkShop.png
  building_upgradeShop.png

Ore sprite names (the raw values of `OreKind`):
  ore_ironium.png, ore_bronzium.png, ore_silverium.png, ore_goldium.png,
  ore_platinum.png, ore_einsteinium.png, ore_emerald.png, ore_ruby.png,
  ore_diamond.png, ore_amazonite.png, ore_dinosaurBones.png,
  ore_religiousArtifact.png, ore_martianSkeleton.png

Animation strips (optional) are a single row of equal frames, read left to
right:
  drill.png          4 frames   drilling effect
  thruster.png       3 frames   thruster flame

Anything missing falls back to the procedural pixel art in PixelArtFactory,
so the app always builds and looks complete.

Source candidate: jerbearxd93-cmyk/motherload-recoded-extract currently holds
only an extraction workflow and no image files, so the art must be produced
from the original game archive before it can be copied here.
