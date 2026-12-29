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
  blank.png                       Empty               50x50  fully open air
  half_up/down/left/right.png     BlockHalfwayDug*    50x50  partially dug tile
  tunnel_0.png .. tunnel_46.png   DirtConnectors      50x50  dug tunnel backdrop
  ore_<kind>.png                  each mineral        50x50  ore tiles
  mothership.png                  Mothership          300x88 the mother ship
  pod_0.png .. pod_4.png          FlyingBladeRotating 70x70  pod, drill spinning
  drill_0.png .. drill_3.png      DrillingDown        70x70  pod, drilling down
  boss.png                        P2Standing          150x200 Mr. Natas

The guardian's animation frames are the original's boss clips, imported whole:
boss_walk_0..9.png (true form walking), boss_walk_natas_0..9.png (Mr. Natas
walking), boss_stick_0..17.png (stick swing), boss_laser_0..8.png (eye-laser
raise and put away), boss_beam_0..32.png (the beam sweeping the hall),
boss_p1_death_0.png, boss_p2_intro_0.jpg, boss_arm_body_0..3.png,
boss_arm_0..19.png, boss_fireball_0..15.png and boss_p2_death_0..10.png.

Every animation frame is its own file in the original, so the frames are listed
by name rather than sliced from a strip. A dug cell is backed by the tunnel
sprite the original picks from the eight cells around it
(PixelArtFactory.tunnelTile(_:)), so tunnels keep the walls of the ground around
them.

The surface buildings are the drawn pictures: fuel_station.png, processor.png,
junk_shop.png and upgrades_shop.png are the buildings with their signs, pumps,
pipes and pads on a green screen, which PixelArtFactory.surfacePicture keys
out, trims and scales to the world. The surface row is drawn to match them
(soil under a grey concrete sidewalk). The old original shop tile sprites and
the cut ground pictures are gone, so no older art can show through behind them.

The hovering save probe is save_probe_sheet.png: five drawn frames side by
side on a green screen, whose lower rotor turns through the loop.
PixelArtFactory.saveProbeFrames keys out the screen and scales each frame to
the probe's place in the world, and the scene plays them in a loop.

The upgrade icons upgrade_<category>_<tier>.png (drill, hull, engine,
fuelTank, radiator and cargoBay, one file per tier above the stock part) are
the updated drawn sprites supplied for the game: each part was cut from its
category sheet into its own picture with the navy sheet background keyed out,
and the stock part keeps its original icon. They are no longer imported.

The three HUD icons hud_inventory.png, hud_options.png and hud_help.png are
the updated drawn sprites for the INV, OPTIONS and HELP buttons, cut from the
supplied reference sheet with its grid background keyed out. They replace the
original's small interface pictures and are not taken from the import list.

Anything missing falls back to the procedural pixel art in PixelArtFactory, so
the app always builds and looks complete.
