Art assets
==========

These are the sprites of the original Motherload, taken from the Motherload
Re:Coded Unity project, which its author rebuilt from the visual assets of the
original Flash game:

  https://gitlab.com/Nemael/motherload-recorded  (public)

The sprites are installed by the "Import original art" workflow
(.github/workflows/import-art.yml) from the manifest in
scripts/art-import.txt, which lists each source sprite and the name it is
installed under here. Push a change to that manifest to re-import them.

The Xcode project copies `Motherload/Art` into `Motherload.app` as a folder
reference, so no code change or project regeneration is needed for the sprites
to be packaged. `PixelArtFactory.bundledImage(_:)` looks for every sprite as
`Art/<name>.png` first, with nearest-neighbour filtering so the pixel art stays
crisp.

Naming, as looked up by PixelArtFactory:

  dirt_0.png .. dirt_4.png        Dirt1 .. Dirt5      50x50  dirt
  hardrock_0.png .. _2.png        Rock1 .. Rock3      50x50  grey rock
  boulder_0.png, boulder_1.png    Rock2, Rock3        50x50  undrillable rock
  gas.png                         Gas                 50x50  gas pocket
  lava_0.png .. lava_2.png        Lava1 .. Lava3      50x50  lava pocket
  bedrock.png                     Darkness            50x50  floor of the mine
  grass_0.png, grass_1.png        Grass1, Grass2      50x50  surface topsoil
  pavement_0.png .. _2.png        Pavement0 .. 2      50x50  paved ground
  blank.png                       Empty               50x50  fully open air
  half_up/down/left/right.png     BlockHalfwayDug*    50x50  partially dug tile
  tunnel_0.png .. tunnel_46.png   DirtConnectors      50x50  dug tunnel backdrop
  ore_<kind>.png                  each mineral        50x50  ore tiles
  shop_101.png .. shop_136.png    Shop101 .. Shop136  50x50  surface buildings
  mothership.png                  Mothership          300x88 the mother ship
  pod_0.png .. pod_4.png          FlyingBladeRotating 70x70  pod, drill spinning
  drill_0.png .. drill_3.png      DrillingDown        70x70  pod, drilling down
  boss.png                        P2Standing          150x200 Mr. Natas

Every animation frame is its own file in the original, so the frames are listed
by name rather than sliced from a strip. The four surface buildings are drawn as
tile grids in the original tile map, so PixelArtFactory stitches their tiles
together: the fuel station is Shop125..Shop130, the mineral processor
Shop110..Shop121, the junk shop Shop101..Shop109 and the upgrade shop
Shop131..Shop136. A dug cell is backed by the tunnel sprite the original picks
from the eight cells around it (PixelArtFactory.tunnelTile(_:)), so tunnels keep
the walls of the ground around them.

The surface buildings also have the newer sculpted look, cut from frames of
the newer gameplay video by scripts/crop_surface_art.py (the frames and boxes
are in scripts/surface-art.txt, with the cut previews in video-review/newer):
fuel_station.png, processor.png, junk_shop.png and upgrades_shop.png are the
buildings with their signs, pumps, pipes and pads, with the dark green sky keyed
out. ground_grass.png and ground_pavement.png are the surface row's brown soil
with its green grass edge and the concrete pad strip over soil. When those
pictures are in the bundle, PixelArtFactory draws the buildings from them in
place of the tile grids and the surface row from the ground pictures; the
classic Shop101..Shop136 tiles stay the fallback.

Anything missing falls back to the procedural pixel art in PixelArtFactory, so
the app always builds and looks complete.
