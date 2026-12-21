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

echo "Imported $(find "$DEST" -name '*.png' | wc -l) sprites into $DEST"
