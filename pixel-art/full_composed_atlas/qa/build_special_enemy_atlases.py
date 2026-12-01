#!/usr/bin/env python3
"""Build dedicated full-character atlases for the Wokou banner and general."""

from __future__ import annotations

import hashlib
import json
from pathlib import Path

from PIL import Image


ROOT = Path(__file__).resolve().parents[3]
SOURCE = ROOT / "pixel-art/full_composed_atlas/source/gemini_unit_refs"
OUTPUT = ROOT / "game/assets/units/full_sheets"
QA = Path(__file__).resolve().parent
FRAME = 128
BASELINE = 124
ALPHA_FLOOR = 32
MASS_ALPHA_THRESHOLD = 24


def sha256(path: Path) -> str:
    digest = hashlib.sha256()
    with path.open("rb") as handle:
        for block in iter(lambda: handle.read(1024 * 1024), b""):
            digest.update(block)
    return digest.hexdigest()


def key_magenta(image: Image.Image) -> Image.Image:
    image = image.convert("RGBA")
    pixels = image.load()
    result = Image.new("RGBA", image.size, (0, 0, 0, 0))
    target = result.load()
    for y in range(image.height):
        for x in range(image.width):
            red, green, blue, alpha = pixels[x, y]
            if alpha < 24:
                continue
            hard_magenta = red > 120 and blue > 120 and green < min(red, blue) * 0.55
            distance = ((255 - red) ** 2 + green**2 + (255 - blue) ** 2) ** 0.5
            chroma = min(red, blue) - green
            distance_key = max(0.0, min(1.0, (distance - 18) / 74))
            chroma_key = (
                max(0.0, min(1.0, (110 - chroma) / 60))
                if min(red, blue) > 135
                else 1.0
            )
            keyed_alpha = 0 if hard_magenta else round(alpha * min(distance_key, chroma_key))
            if keyed_alpha >= ALPHA_FLOOR:
                target[x, y] = (red, green, blue, keyed_alpha)
    return result


def components(image: Image.Image) -> list[dict]:
    width, height = image.size
    pixels = image.load()
    visited = bytearray(width * height)
    result: list[dict] = []
    for y in range(height):
        for x in range(width):
            index = y * width + x
            if visited[index] or pixels[x, y][3] < ALPHA_FLOOR:
                visited[index] = 1
                continue
            stack = [(x, y)]
            visited[index] = 1
            points: list[tuple[int, int]] = []
            while stack:
                current_x, current_y = stack.pop()
                points.append((current_x, current_y))
                for delta_x in (-1, 0, 1):
                    for delta_y in (-1, 0, 1):
                        next_x = current_x + delta_x
                        next_y = current_y + delta_y
                        if next_x < 0 or next_y < 0 or next_x >= width or next_y >= height:
                            continue
                        next_index = next_y * width + next_x
                        if visited[next_index] or pixels[next_x, next_y][3] < ALPHA_FLOOR:
                            continue
                        visited[next_index] = 1
                        stack.append((next_x, next_y))
            xs = [point[0] for point in points]
            ys = [point[1] for point in points]
            result.append({
                "area": len(points),
                "bbox": [min(xs), min(ys), max(xs) - min(xs) + 1, max(ys) - min(ys) + 1],
                "points": points,
            })
    return result


def crop_components(
    image: Image.Image,
    bbox: tuple[int, int, int, int],
    minimum_area: int,
) -> tuple[Image.Image, tuple[int, int, int, int]]:
    crop = image.crop(bbox)
    mask = Image.new("L", crop.size, 0)
    mask_pixels = mask.load()
    for component in components(crop):
        if component["area"] < minimum_area:
            continue
        for x, y in component["points"]:
            mask_pixels[x, y] = 255
    source_pixels = crop.load()
    for y in range(crop.height):
        for x in range(crop.width):
            if mask_pixels[x, y] == 0:
                red, green, blue, _alpha = source_pixels[x, y]
                source_pixels[x, y] = (red, green, blue, 0)
    alpha_bbox = mask.getbbox()
    if alpha_bbox is None:
        raise ValueError(f"empty component crop: {bbox}")
    left, top, right, bottom = alpha_bbox
    return crop.crop(alpha_bbox), (
        bbox[0] + left,
        bbox[1] + top,
        right - left,
        bottom - top,
    )


def strip_frames(path: Path) -> list[tuple[Image.Image, tuple[int, int, int, int]]]:
    image = key_magenta(Image.open(path))
    found = [component for component in components(image) if component["area"] >= 300]
    found.sort(key=lambda component: component["bbox"][0])
    if len(found) != 4:
        raise ValueError(f"{path.name}: expected 4 complete characters, got {len(found)}")
    frames = []
    for component in found:
        x, y, width, height = component["bbox"]
        frames.append(crop_components(image, (x, y, x + width, y + height), 300))
    return frames


def selected_frames(
    path: Path,
    boxes: list[tuple[int, int, int, int]],
) -> list[tuple[Image.Image, tuple[int, int, int, int]]]:
    image = key_magenta(Image.open(path))
    return [crop_components(image, box, 100) for box in boxes]


def grid_frames(path: Path, columns: int, rows: int) -> list[tuple[Image.Image, tuple[int, int, int, int]]]:
    image = key_magenta(Image.open(path))
    frames = []
    cell_width = image.width / columns
    cell_height = image.height / rows
    for row in range(rows):
        for column in range(columns):
            x0 = round(column * cell_width)
            x1 = round((column + 1) * cell_width)
            y0 = round(row * cell_height)
            y1 = round((row + 1) * cell_height)
            frames.append(crop_components(image, (x0, y0, x1, y1), 200))
    return frames


def clear_small_components(image: Image.Image, minimum_area: int = 100) -> None:
    pixels = image.load()
    for component in components(image):
        if component["area"] >= minimum_area:
            continue
        for x, y in component["points"]:
            red, green, blue, _alpha = pixels[x, y]
            pixels[x, y] = (red, green, blue, 0)


def horizontal_mass_anchor(image: Image.Image) -> float:
    alpha = image.getchannel("A")
    pixels = alpha.load()
    columns = [0] * image.width
    for y in range(image.height):
        for x in range(image.width):
            value = pixels[x, y]
            if value >= MASS_ALPHA_THRESHOLD:
                columns[x] += value
    half_mass = sum(columns) / 2.0
    accumulated = 0
    for x, mass in enumerate(columns):
        accumulated += mass
        if accumulated >= half_mass:
            return x + 0.5
    return image.width / 2.0


def build_sheet(
    name: str,
    source_paths: list[Path],
    frames: list[tuple[Image.Image, tuple[int, int, int, int]]],
) -> dict:
    if len(frames) != 8:
        raise ValueError(f"{name}: expected 8 frames, got {len(frames)}")
    max_width = max(frame.width for frame, _bbox in frames)
    max_height = max(frame.height for frame, _bbox in frames)
    scale = min((FRAME - 12) / max_width, (BASELINE - 4) / max_height)
    canvas = Image.new("RGBA", (8 * FRAME, FRAME), (0, 0, 0, 0))
    placements = []
    for column, (frame, source_bbox) in enumerate(frames):
        size = (
            max(1, round(frame.width * scale)),
            max(1, round(frame.height * scale)),
        )
        normalized = frame.resize(size, Image.Resampling.LANCZOS)
        anchor = horizontal_mass_anchor(normalized)
        left = column * FRAME + round(FRAME / 2 - anchor)
        if left < column * FRAME or left + size[0] > (column + 1) * FRAME:
            raise ValueError(f"{name} column {column}: mass-centered frame crosses its cell")
        top = BASELINE - size[1]
        canvas.alpha_composite(normalized, (left, top))
        placements.append({
            "row": 0,
            "column": column,
            "row_name": "walk",
            "frame": column,
            "bbox": [left, top, size[0], size[1]],
            "source_bbox": list(source_bbox),
            "runtime_horizontal_mass_anchor": round(anchor + (left - column * FRAME), 2),
        })
    clear_small_components(canvas)
    OUTPUT.mkdir(parents=True, exist_ok=True)
    output_path = OUTPUT / f"{name}.webp"
    canvas.save(output_path, "WEBP", lossless=True, method=6)
    preview = Image.new("RGBA", canvas.size, (12, 16, 28, 255))
    preview.alpha_composite(canvas)
    preview.resize((canvas.width * 2, canvas.height * 2), Image.Resampling.NEAREST).save(
        QA / f"{name}_preview.png"
    )
    metadata = {
        "sources": [
            {"path": str(path.relative_to(ROOT)), "sha256": sha256(path)}
            for path in source_paths
        ],
        "runtime": str(output_path.relative_to(ROOT / "game")),
        "runtime_sha256": sha256(output_path),
        "columns": 8,
        "rows": 1,
        "cell_size": [FRAME, FRAME],
        "row_names": ["walk"],
        "scale": scale,
        "frames": placements,
        "runtime_size": list(canvas.size),
        "runtime_bytes": output_path.stat().st_size,
    }
    (QA / f"{name}.json").write_text(
        json.dumps(metadata, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    return metadata


def main() -> None:
    banner_first = SOURCE / "enemy_banner_walk_01_04_v2.png"
    banner_second = SOURCE / "enemy_banner_walk_05_08_v1.png"
    banner_frames = strip_frames(banner_first)
    banner_frames += selected_frames(
        banner_second,
        [
            (59, 0, 357, 492),
            (642, 0, 997, 492),
            (1380, 0, 1652, 492),
            (1652, 0, 2007, 493),
        ],
    )
    build_sheet("enemy_banner_walk", [banner_first, banner_second], banner_frames)

    general_source = SOURCE / "enemy_general_walk_v2.png"
    general_frames = grid_frames(general_source, 4, 2)
    build_sheet("enemy_general_walk", [general_source], general_frames)


if __name__ == "__main__":
    main()
