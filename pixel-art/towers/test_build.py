"""Force generated sprites and formal tower runtime data to stay linked."""
from __future__ import annotations

import json
import sys
import unittest
from pathlib import Path

from PIL import Image, ImageChops

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "pixel-art/towers"))
import build  # noqa: E402


class TowerAssetPipelineTest(unittest.TestCase):
    def _assert_matches(self, path: Path, expected: Image.Image) -> None:
        self.assertTrue(path.is_file(), f"missing asset: {path}")
        actual = Image.open(path).convert("RGBA")
        self.assertIsNone(
            ImageChops.difference(actual.getchannel("A"), expected.getchannel("A")).getbbox(),
            f"{path.name}: alpha channel drifted from the generator",
        )
        self.assertEqual(
            [p[:3] for p in actual.get_flattened_data() if p[3] > 0],
            [p[:3] for p in expected.get_flattened_data() if p[3] > 0],
            f"{path.name}: RGB drifted from the generator",
        )

    def test_source_to_runtime_tower_assets_are_current(self) -> None:
        source = Image.open(build.SOURCE).convert("RGBA")
        self.assertEqual(source.size, (2172, 724), "tower atlas must stay a 3x1 sheet")
        definitions = json.loads(build.DATA.read_text(encoding="utf-8"))["towers"]
        expected = {"watchtower": 0, "arrow_tower": 1, "dragon_tower": 2}
        self.assertEqual(set(definitions), set(expected))

        for tower_id, cell_index in expected.items():
            definition = definitions[tower_id]
            self.assertEqual(
                definition["art_source"], "pixel-art/overhead_buildings/source/towers_atlas.png"
            )
            self.assertEqual(definition["art_cell"], cell_index)
            self.assertEqual(definition["texture"], f"res://assets/units/towers/{tower_id}.webp")

        for tower_id, expected_image in build.build():
            self.assertEqual(expected_image.size, build.SIZE)
            self.assertIsNotNone(expected_image.getchannel("A").getbbox())
            self.assertEqual(expected_image.getpixel((0, 0))[3], 0)
            for suffix in ("png", "webp"):
                self._assert_matches(build.OUT / f"{tower_id}.{suffix}", expected_image)

    def test_generated_crossbow_asset_is_current(self) -> None:
        metadata = build.validate_weapon_metadata()
        self.assertEqual(metadata["generator"], "pixel-art/towers/build.py")
        self.assertEqual(metadata["design"], build.WEAPON_DESIGN)
        self.assertEqual(metadata["aim_native"], "up")
        self.assertEqual(metadata["texture"], "res://assets/units/towers/tower_crossbow.webp")
        self.assertEqual(metadata["anchor"], [build.WEAPON_SIZE // 2] * 2)

        expected = build.build_crossbow()
        self.assertEqual(expected.size, (build.WEAPON_SIZE, build.WEAPON_SIZE))
        self.assertIsNotNone(expected.getchannel("A").getbbox())
        self.assertEqual(expected.getpixel((0, 0))[3], 0)
        for suffix in ("png", "webp"):
            self._assert_matches(build.OUT / f"tower_crossbow.{suffix}", expected)

    def test_crossbow_art_points_up_and_reads_at_runtime_scale(self) -> None:
        sprite = build.build_crossbow()
        alpha = sprite.getchannel("A")
        left, top, right, bottom = alpha.getbbox()
        # The bolt head must reach the top of the canvas: the runtime rotates this
        # sprite straight onto the aim angle, so a sideways composition would aim
        # a quarter turn away from the actual projectile direction.
        self.assertLessEqual(top, 2, "bolt head must sit at the top edge for an up-facing axis")
        self.assertGreaterEqual(bottom, build.WEAPON_SIZE - 3, "mount must reach the bottom edge")
        self.assertLessEqual(abs((left + right) / 2 - build.WEAPON_SIZE / 2), 1.5, "art must be centred")
        # Detailed silhouettes vanish once the sprite is point-sampled to ~60 px,
        # so the component is authored at the size it is drawn at.
        self.assertLessEqual(build.WEAPON_SIZE, 64)
        self.assertGreater(sum(1 for p in sprite.get_flattened_data() if p[3] > 0), build.WEAPON_SIZE * 8)

    def test_tower_aim_overlay_uses_generated_crossbow_texture(self) -> None:
        source = (ROOT / "game/scripts/actors/battlefield.gd").read_text(encoding="utf-8")
        start = source.index("func _draw_tower_weapon(")
        end = source.index("func _draw_tower_shots()", start)
        section = source[start:end]
        self.assertIn("draw_texture_rect", section)
        self.assertIn("+ PI * 0.5", section)
        self.assertNotIn("PI * 0.75", section)
        self.assertIn('"weapon_tex"', source)
        self.assertNotIn("draw_line", section)
        self.assertNotIn("draw_colored_polygon", section)


if __name__ == "__main__":
    unittest.main()
