#!/usr/bin/env bash
# Copies the original Motherload sprites out of a checkout of the Motherload
# Re:Coded Unity project into Motherload/Art, renaming them to the names
# PixelArtFactory looks up. Fails loudly when a source sprite is missing, so a
# wrong path is caught by the import run instead of silently falling back to
# the procedural art.
set -euo pipefail

SOURCE="${1:-recoded}"
DEST="Motherload/Art"
MANIFEST="scripts/art-import.txt"
mkdir -p "$DEST"

copy() {
    local src="$SOURCE/$1" dst="$DEST/$2"
    if [[ ! -f "$src" ]]; then
        echo "::error::Missing source sprite: $src"
        exit 1
    fi
    cp "$src" "$dst"
}

while IFS='|' read -r src dst; do
    [[ -z "$src" || "$src" == \#* ]] && continue
    copy "Assets/Resources/$src" "$dst"
done < "$MANIFEST"

# Dug-out tunnels: one backdrop per arrangement of earth around the hole.
for n in $(seq 0 46); do
    copy "Assets/Resources/Blocks/DirtConnectors/$n.png" "tunnel_$n.png"
done

# Surface buildings: each building is a tile grid drawn from Shop101..Shop136.
for n in $(seq 101 121) $(seq 125 136); do
    copy "Assets/Resources/Blocks/Shop$n.png" "shop_$n.png"
done

# The original game's sounds and music, installed in Motherload/Audio.
AUDIO="Motherload/Audio"
mkdir -p "$AUDIO"
copy_audio() {
    local src="$SOURCE/Assets/Resources/$1" dst="$AUDIO/$2"
    if [[ ! -f "$src" ]]; then
        echo "::error::Missing source sound: $src"
        exit 1
    fi
    cp "$src" "$dst"
}

# Music
copy_audio "Sounds/Music/MainLevelMusic.mp3" "music_level.mp3"
copy_audio "Sounds/Music/BossMusic.mp3" "music_boss.mp3"
copy_audio "Sounds/Music/ShopMusic.mp3" "music_shop.mp3"

# Interface, items and machine sounds
copy_audio "Sounds/Menus/Purchase.mp3" "sfx_purchase.mp3"
copy_audio "Sounds/Menus/SellMinerals.mp3" "sfx_sellminerals.mp3"
copy_audio "Sounds/Menus/SelectUpgrade.wav" "sfx_selectupgrade.wav"
copy_audio "Sounds/Menus/SelectUpgradeCategory.wav" "sfx_selectcategory.wav"
copy_audio "Sounds/Menus/Transmission.mp3" "sfx_transmission.mp3"
copy_audio "Sounds/Menus/Error.mp3" "sfx_error.mp3"
copy_audio "Sounds/Menus/Spark.mp3" "sfx_spark.mp3"
copy_audio "Sounds/Menus/JettisonMineral.mp3" "sfx_jettison.mp3"
copy_audio "Sounds/Menus/ComputerTypeLetter.mp3" "sfx_type.mp3"
copy_audio "Sounds/Items/Dynamite.mp3" "sfx_dynamite.mp3"
copy_audio "Sounds/Items/C4.mp3" "sfx_c4.mp3"
copy_audio "Sounds/Items/Refuel.mp3" "sfx_refuel.mp3"
copy_audio "Sounds/Items/Nanobots.mp3" "sfx_nanobots.mp3"
copy_audio "Sounds/Items/QuantumTeleporter.mp3" "sfx_quantumteleporter.mp3"
copy_audio "Sounds/Items/MatterTransmitter.mp3" "sfx_mattertransmitter.mp3"
copy_audio "Sounds/Mineral/MineralGet.wav" "sfx_mineralget.wav"
copy_audio "Sounds/Mineral/Lava.mp3" "sfx_lava.mp3"
copy_audio "Sounds/Warnings/FuelLow.wav" "sfx_fuellow.wav"
copy_audio "Sounds/Player/Crash.mp3" "sfx_crash.mp3"
copy_audio "Sounds/Player/KillPlayer.mp3" "sfx_killplayer.mp3"
copy_audio "Sounds/Player/IdleBaseLoop.wav" "loop_idle.wav"
copy_audio "Sounds/Player/RotorBaseLoop.wav" "loop_rotor.wav"
copy_audio "Sounds/Drill/DrillBaseLoop.wav" "loop_drill.wav"
copy_audio "Sounds/DrillClink/Clink.mp3" "sfx_clink.mp3"
copy_audio "Sounds/Boss/P1Damage1.mp3" "sfx_bosshit.mp3"
copy_audio "Sounds/Boss/P1Death.mp3" "sfx_bossdeath.mp3"
copy_audio "Sounds/Boss/P2HitArm.mp3" "sfx_bossharm.mp3"
copy_audio "Sounds/Boss/P2Fireball.mp3" "sfx_bossfireball.mp3"

echo "Imported $(find "$DEST" -name '*.png' | wc -l) sprites into $DEST"
echo "Imported $(find "$AUDIO" -type f | wc -l) sounds into $AUDIO"

# Explosions: the original's three animated blasts for dynamite and C4.
i=0
for n in 1669 1671 1673 1675 1677 1679 1681 1683 1685 1687 1689 1691; do
    copy "Assets/Resources/ExplosionAnimations/Explosion1/$n.png" "boom_a_$i.png"
    i=$((i + 1))
done
i=0
for n in 1694 1696 1698 1700 1702 1704 1706 1708 1710; do
    copy "Assets/Resources/ExplosionAnimations/Explosion2/$n.png" "boom_b_$i.png"
    i=$((i + 1))
done
i=0
for n in 1713 1715 1717 1719 1721 1723 1725 1727 1729; do
    copy "Assets/Resources/ExplosionAnimations/Explosion3/$n.png" "boom_c_$i.png"
    i=$((i + 1))
done

# The pod breaking up when the hull gives way.
i=0
for n in $(seq -w 1 17); do
    copy "Assets/Resources/PlayerAnimations/PlayerDestruction/PlayerDies$n.png" "dies_$i.png"
    i=$((i + 1))
done

# The guardian walking through its hall.
i=0
for n in 1760 1762 1764 1766 1768 1770 1772 1774 1776 1778; do
    copy "Assets/Resources/BossAnimation/P2Walking/$n.png" "boss_walk_$i.png"
    i=$((i + 1))
done

# Mr. Natas before the pod: his walk, his stick and eye-laser attacks and
# the frame he falls on when his first stage is beaten.
i=0
for n in 18 20 22 24 26 28 30 32 34 36; do
    copy "Assets/Resources/BossAnimation/P1Walk/$n.png" "boss_walk_natas_$i.png"
    i=$((i + 1))
done
i=0
for n in 1878 1880 1882 1884 1892 1894 1896 1898 1900 1903 1906 1909 1912 1915 1917 1919 1921 1923; do
    copy "Assets/Resources/BossAnimation/P1StickAttack/$n.png" "boss_stick_$i.png"
    i=$((i + 1))
done
i=0
for n in 1878 1880 1882 1884 1892 1894 1896 1898 1900; do
    copy "Assets/Resources/BossAnimation/P1LaserAttack/$n.png" "boss_laser_$i.png"
    i=$((i + 1))
done
i=0
for n in $(seq 1 33); do
    copy "Assets/Resources/BossAnimation/P1LaserAttack/$n.png" "boss_beam_$i.png"
    i=$((i + 1))
done
copy "Assets/Resources/BossAnimation/P1Death/DeathTransparent.png" "boss_p1_death_0.png"

# The guardian's true form: his appearance, his body and arm as the arm
# pushes out, his fireball, and his death.
copy "Assets/Resources/BossAnimation/P2Intro/1752.jpg" "boss_p2_intro_0.jpg"
i=0
for n in 1783 1785 1787 1789; do
    copy "Assets/Resources/BossAnimation/P2ArmAttack/$n.png" "boss_arm_body_$i.png"
    i=$((i + 1))
done
i=0
for n in $(seq 1 20); do
    copy "Assets/Resources/BossAnimation/P2ArmAttack/$n.png" "boss_arm_$i.png"
    i=$((i + 1))
done
i=0
for n in 1673 1696 1698 1833 1835 1837 1839 1841 1843 1845 1847 1849 1851 1698 1696 1673; do
    copy "Assets/Resources/BossAnimation/P2FireballAttack/$n.png" "boss_fireball_$i.png"
    i=$((i + 1))
done
i=0
for n in 1854 1856 1858 1860 1862 1864 1866 1868 1870 1872 1874; do
    copy "Assets/Resources/BossAnimation/P2Death/$n.png" "boss_p2_death_$i.png"
    i=$((i + 1))
done

echo "Imported $(find "$DEST" -name '*.png' | wc -l) sprites in total"

# The pod's own transitions: the drill coming out, the pod resting on the
# ground and the blades opening out at the surface.
i=0
for n in 426 428 430 432 434 436 438 440 442; do
    copy "Assets/Resources/PlayerAnimations/GettingDownDrillOut/$n.png" "drill_out_$i.png"
    i=$((i + 1))
done
i=0
for n in 354 356 358 360 362 364 366; do
    copy "Assets/Resources/PlayerAnimations/MovingOnGround/$n.png" "ground_$i.png"
    i=$((i + 1))
done
# The last resting frame is named with an "IDLE SPRITE" suffix in the source.
copy "Assets/Resources/PlayerAnimations/MovingOnGround/368 IDLE SPRITE.png" "ground_$i.png"
i=0
# The blades opening out at the surface; the original's closing clip runs
# these same frames back in before the pod digs.
for n in 381 383 385 387 389 391 393 395 397 399 401 405; do
    copy "Assets/Resources/PlayerAnimations/FlyingOpeningBlades/$n.png" "open_$i.png"
    i=$((i + 1))
done

# The two teleporters' warps: the Matter Transmitter's forty-seven frames
# and the Quantum Teleporter's forty-two, which the end of the warp runs back.
i=0
for n in $(seq 1571 2 1663); do
    copy "Assets/Resources/PlayerAnimations/SafeTeleport/$n.png" "teleport_safe_$i.png"
    i=$((i + 1))
done
i=0
for n in $(seq 1484 2 1566); do
    copy "Assets/Resources/PlayerAnimations/RiskyTeleport/$n.png" "teleport_risky_$i.png"
    i=$((i + 1))
done

# The original game's fonts, installed in Motherload/Fonts and registered when
# the app starts so the game's text is drawn in the original's faces.
FONTS="Motherload/Fonts"
mkdir -p "$FONTS"
copy_font() {
    local src="$SOURCE/Assets/MyFonts/$1" dst="$FONTS/$1"
    if [[ ! -f "$src" ]]; then
        echo "::error::Missing source font: $src"
        exit 1
    fi
    cp "$src" "$dst"
}
for name in "39_Arial.ttf" "214_Arial Black.ttf" "274_Arial Black.ttf" \
    "240__typewriter.ttf" "313__sans_12pt_st.ttf" "677_Wingdings 3.ttf" \
    "861_Courier New TUR.ttf"; do
    copy_font "$name"
done
echo "Imported $(find "$FONTS" -name '*.ttf' | wc -l) fonts into $FONTS"
