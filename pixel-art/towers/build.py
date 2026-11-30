#!/usr/bin/env python3
"""Rebuild formal arrow-tower sprites and the mounted crossbow component."""
from __future__ import annotations

import importlib.util
import json
from pathlib import Path
import sys

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "pixel-art/overhead_buildings/source/towers_atlas.png"
DATA = ROOT / "game/data/towers.json"
OUT = ROOT / "game/assets/units/towers"
PREVIEW = ROOT / "pixel-art/towers/preview.png"
SIZE = (168, 168)
KEY = (0, 255, 0)
KEY_TOLERANCE = 210
PADDING = 5

# The mounted weapon is authored procedurally instead of cropped from a generated
# prop sheet: the tower is drawn top-down, so the crossbow has to be top-down as
# well, and it has to survive point sampling down to ~60 px on screen. A detailed
# 168 px icon collapses into an unreadable blob at that size, and any 3/4 or side
# view icon reads as a sheet of plywood once it is rotated to track a target.
WEAPON_SIZE = 56
WEAPON_DESIGN = "topdown_nu"
WEAPON_ART_GENERATOR = "pixel-art/towers/build.py"

W_OUTLINE = (12, 9, 6, 255)
W_IRON_D = (47, 57, 65, 255)
W_IRON_M = (80, 97, 110, 255)
W_IRON_L = (134, 155, 172, 255)
W_STEEL = (206, 224, 238, 255)
W_WOOD_D = (54, 33, 14, 255)
W_WOOD_M = (78, 50, 23, 255)
W_WOOD_L = (108, 72, 35, 255)
W_BRZ_D = (94, 66, 24, 255)
W_BRZ_M = (172, 128, 54, 255)
W_BRZ_L = (222, 182, 100, 255)
W_STRING = (160, 178, 192, 255)
W_SHAFT = (236, 216, 172, 255)


def _load_roof_builder():
    """Load the sibling roof cutter without shadowing this module name."""
    path = ROOT / "pixel-art/overhead_buildings/build.py"
    spec = importlib.util.spec_from_file_location("roof_build", path)
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def _cell_bounds(width: int, height: int, columns: int, column: int) -> tuple[int, int, int, int]:
    return (round(column * width / columns), 0, round((column + 1) * width / columns), height)


def _grid_cell_bounds(width: int, height: int, columns: int, rows: int, index: int) -> tuple[int, int, int, int]:
    row, column = divmod(index, columns)
    return (
        round(column * width / columns),
        round(row * height / rows),
        round((column + 1) * width / columns),
        round((row + 1) * height / rows),
    )


def _remove_key(image: Image.Image) -> Image.Image:
    rgba = image.convert("RGBA")
    pixels = rgba.load()
    kr, kg, kb = KEY
    for y in range(rgba.height):
        for x in range(rgba.width):
            r, g, b, alpha = pixels[x, y]
            if alpha == 0:
                continue
            distance = (r - kr) ** 2 + (g - kg) ** 2 + (b - kb) ** 2
            if distance <= KEY_TOLERANCE**2:
                pixels[x, y] = (r, g, b, 0)
    return rgba


def _fit_tower(cell: Image.Image) -> Image.Image:
    keyed = _load_roof_builder().remove_connected_background(cell)
    bbox = keyed.getchannel("A").getbbox()
    if bbox is None:
        raise ValueError("tower cell has no opaque pixels after chroma removal")
    content = keyed.crop(bbox)
    max_w = SIZE[0] - PADDING * 2
    max_h = SIZE[1] - PADDING * 2
    scale = min(max_w / content.width, max_h / content.height)
    fitted = content.resize(
        (max(1, round(content.width * scale)), max(1, round(content.height * scale))),
        Image.Resampling.NEAREST,
    )
    canvas = Image.new("RGBA", SIZE, (0, 0, 0, 0))
    canvas.alpha_composite(fitted, ((SIZE[0] - fitted.width) // 2, SIZE[1] - PADDING - fitted.height))
    return canvas


def build_crossbow() -> Image.Image:
    """Draw the mounted repeating crossbow.

    Orientation: the muzzle points up (-Y) at zero rotation, so the runtime can
    map its aim angle directly onto the sprite with a constant quarter-turn.
    """
    size = WEAPON_SIZE
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    px = img.load()
    draw = ImageDraw.Draw(img)
    cx = size // 2
    span = 18
    tip_y = 27.0
    mid_y = 12.0

    def arc_y(x: int) -> float:
        # Parabolic limb arc: flat over the middle, sweeping back at the tips,
        # which is how a strung bow looks from directly above.
        t = min(1.0, abs(x - cx) / span)
        return mid_y + (tip_y - mid_y) * (t**2.0)

    # ---- bow limbs ------------------------------------------------------
    for x in range(cx - span, cx + span + 1):
        t = min(1.0, abs(x - cx) / span)
        half = 5.0 - 2.4 * t
        cy = arc_y(x)
        top = int(round(cy - half))
        bottom = int(round(cy + half))
        for y in range(top, bottom + 1):
            if not 0 <= y < size:
                continue
            if y <= top or y >= bottom:
                px[x, y] = W_OUTLINE
            elif y <= top + 1 and abs(x - cx) < span - 2:
                px[x, y] = W_IRON_L
            elif y >= bottom - 1:
                px[x, y] = W_IRON_D
            else:
                px[x, y] = W_IRON_M
    for x in (cx - span, cx - span + 1, cx + span - 1, cx + span):
        cy = arc_y(x)
        for y in range(int(cy - 2), int(cy + 3)):
            if 0 <= y < size:
                px[x, y] = W_BRZ_M if y < cy else W_BRZ_D

    # ---- bowstring ------------------------------------------------------
    nock_y = 37
    tips = (
        (cx - span + 1, int(arc_y(cx - span + 1))),
        (cx + span - 1, int(arc_y(cx + span - 1))),
    )
    for tip in tips:
        draw.line([tip, (cx, nock_y)], fill=W_STRING, width=1)

    # ---- wooden stock ---------------------------------------------------
    draw.rectangle([cx - 5, 17, cx + 5, 52], fill=W_OUTLINE)
    draw.rectangle([cx - 4, 17, cx + 4, 51], fill=W_WOOD_M)
    draw.rectangle([cx - 4, 17, cx - 3, 51], fill=W_WOOD_L)
    draw.rectangle([cx + 3, 17, cx + 4, 51], fill=W_WOOD_D)

    # ---- loaded bolt ----------------------------------------------------
    draw.polygon([(cx, 1), (cx - 3, 8), (cx + 3, 8)], fill=W_OUTLINE)
    draw.polygon([(cx, 2), (cx - 2, 8), (cx + 2, 8)], fill=W_STEEL)
    draw.rectangle([cx - 2, 7, cx + 2, 34], fill=W_OUTLINE)
    draw.rectangle([cx - 1, 8, cx + 1, 33], fill=W_SHAFT)

    # ---- bronze fittings: front band, trigger housing, rear sight --------
    for band_y in (20, 29):
        draw.rectangle([cx - 5, band_y, cx + 5, band_y + 2], fill=W_OUTLINE)
        draw.rectangle([cx - 4, band_y, cx + 4, band_y + 1], fill=W_BRZ_M)
    draw.rectangle([cx - 5, 34, cx + 5, 39], fill=W_OUTLINE)
    draw.rectangle([cx - 4, 34, cx + 4, 38], fill=W_BRZ_M)
    draw.rectangle([cx - 4, 34, cx + 4, 35], fill=W_BRZ_L)
    draw.rectangle([cx - 1, 36, cx + 1, 38], fill=W_BRZ_D)
    draw.rectangle([cx - 2, 31, cx + 2, 33], fill=W_BRZ_L)

    # ---- wooden mount bed with bronze brackets --------------------------
    draw.rectangle([cx - 7, 43, cx + 7, 53], fill=W_OUTLINE)
    draw.rectangle([cx - 6, 44, cx + 6, 52], fill=W_WOOD_D)
    draw.rectangle([cx - 6, 44, cx + 6, 45], fill=W_WOOD_M)
    for bracket_x in (cx - 6, cx + 4):
        draw.rectangle([bracket_x, 46, bracket_x + 2, 51], fill=W_BRZ_M)
    draw.rectangle([cx - 3, 46, cx + 3, 51], fill=(34, 40, 46, 255))
    draw.rectangle([cx - 2, 47, cx + 2, 49], fill=W_IRON_D)
    return img


def validate_weapon_metadata(data: dict | None = None) -> dict:
    """Force towers.json to keep describing the generated crossbow."""
    if data is None:
        data = json.loads(DATA.read_text(encoding="utf-8"))
    weapon_art = data.get("weapon_art", {})
    if weapon_art.get("generator") != WEAPON_ART_GENERATOR:
        raise ValueError("tower crossbow is not registered as a generated component")
    if weapon_art.get("design") != WEAPON_DESIGN:
        raise ValueError(f"tower crossbow design must be {WEAPON_DESIGN}")
    if weapon_art.get("aim_native") != "up":
        raise ValueError("tower crossbow art must be authored pointing up")
    if weapon_art.get("texture") != "res://assets/units/towers/tower_crossbow.webp":
        raise ValueError("tower crossbow runtime texture is not registered")
    return weapon_art


def build() -> list[tuple[str, Image.Image]]:
    if not SOURCE.is_file():
        raise FileNotFoundError(f"missing generated tower source: {SOURCE}")
    source = Image.open(SOURCE).convert("RGBA")
    data = json.loads(DATA.read_text(encoding="utf-8"))
    definitions = data.get("towers", {})
    if len(definitions) != 3:
        raise ValueError("expected exactly three formal tower definitions")
    result: list[tuple[str, Image.Image]] = []
    for tower_id in ("watchtower", "arrow_tower", "dragon_tower"):
        definition = definitions.get(tower_id)
        if not isinstance(definition, dict):
            raise ValueError(f"missing tower definition: {tower_id}")
        if definition.get("art_source") != "pixel-art/overhead_buildings/source/towers_atlas.png":
            raise ValueError(f"{tower_id} does not declare the generated tower source")
        cell_index = int(definition.get("art_cell", -1))
        if not 0 <= cell_index < 3:
            raise ValueError(f"invalid generated source cell for {tower_id}: {cell_index}")
        bounds = _grid_cell_bounds(source.width, source.height, 3, 1, cell_index)
        result.append((tower_id, _fit_tower(source.crop(bounds))))
    return result


def _write_previews(sprites: list[tuple[str, Image.Image]], crossbow: Image.Image) -> None:
    pad = 10
    sheet = Image.new(
        "RGBA",
        (SIZE[0] * len(sprites) + pad * (len(sprites) + 1), SIZE[1] + pad * 2),
        (20, 24, 30, 255),
    )
    draw = ImageDraw.Draw(sheet)
    for index, (tower_id, sprite) in enumerate(sprites):
        x = pad + index * (SIZE[0] + pad)
        sheet.alpha_composite(sprite, (x, pad))
        draw.text((x + 4, pad + 4), tower_id, fill=(255, 240, 190, 255), stroke_width=1, stroke_fill=(20, 24, 30, 255))
    PREVIEW.parent.mkdir(parents=True, exist_ok=True)
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.Resampling.NEAREST).save(PREVIEW)

    card_size = WEAPON_SIZE * 4
    card = Image.new("RGBA", (card_size, card_size + 16), (38, 46, 56, 255))
    for row in range(0, card_size, 8):
        for col in range(0, card_size, 8):
            if (row // 8 + col // 8) % 2 == 0:
                ImageDraw.Draw(card).rectangle([col, row, col + 7, row + 7], fill=(48, 57, 68, 255))
    card.alpha_composite(
        crossbow.resize((card_size, card_size), Image.Resampling.NEAREST),
        (0, 16),
    )
    ImageDraw.Draw(card).text(
        (6, 3), f"{WEAPON_DESIGN} · aim up · {WEAPON_SIZE}px", fill=(255, 241, 202, 255)
    )
    card.save(ROOT / "pixel-art/towers/crossbow_preview.png")

    mounted = sprites[0][1].copy()
    drawn = 60
    aim = crossbow.rotate(45, resample=Image.Resampling.NEAREST).resize((drawn, drawn), Image.Resampling.NEAREST)
    mounted.alpha_composite(aim, ((SIZE[0] - drawn) // 2, round(SIZE[1] * 0.33) - drawn // 2))
    mounted.resize((SIZE[0] * 3, SIZE[1] * 3), Image.Resampling.NEAREST).save(
        ROOT / "pixel-art/towers/tower_weapon_preview.png"
    )


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    sprites = build()
    for tower_id, sprite in sprites:
        sprite.save(OUT / f"{tower_id}.png", optimize=True)
        sprite.save(OUT / f"{tower_id}.webp", lossless=True, quality=100, method=6)
        print(f"built source cell -> game/assets/units/towers/{tower_id}.png + .webp")

    crossbow = build_crossbow()
    crossbow.save(OUT / "tower_crossbow.png", optimize=True)
    crossbow.save(OUT / "tower_crossbow.webp", lossless=True, quality=100, method=6)
    print(f"built {WEAPON_DESIGN} crossbow -> game/assets/units/towers/tower_crossbow.png + .webp")

    _write_previews(sprites, crossbow)
    print(f"wrote {PREVIEW}")


if __name__ == "__main__":
    main()
