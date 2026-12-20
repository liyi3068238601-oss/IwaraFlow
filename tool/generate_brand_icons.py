"""Generate IwaraFlow P2-a brand icon PNGs for Android and iOS using Pillow."""

from __future__ import annotations

import math
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent

BRAND_PINK = (242, 92, 138)  # #F25C8A
WHITE = (255, 255, 255)
TRANSPARENT = (0, 0, 0, 0)

CANVAS_SIZE = 1024.0
SUPERSAMPLE = 4
ARC_SEGMENTS = 64
BEZIER_SEGMENTS = 96


def sample_quarter_arc(
    cx: float,
    cy: float,
    r: float,
    start_deg: float,
    end_deg: float,
    segments: int = ARC_SEGMENTS,
) -> list[tuple[float, float]]:
    pts: list[tuple[float, float]] = []
    for i in range(1, segments + 1):
        t = i / segments
        angle = math.radians(start_deg + (end_deg - start_deg) * t)
        pts.append((cx + r * math.cos(angle), cy + r * math.sin(angle)))
    return pts


def sample_cubic_bezier(
    p0: tuple[float, float],
    p1: tuple[float, float],
    p2: tuple[float, float],
    p3: tuple[float, float],
    segments: int = BEZIER_SEGMENTS,
) -> list[tuple[float, float]]:
    pts: list[tuple[float, float]] = []
    for i in range(1, segments + 1):
        t = i / segments
        mt = 1.0 - t
        x = (
            mt**3 * p0[0]
            + 3 * mt**2 * t * p1[0]
            + 3 * mt * t**2 * p2[0]
            + t**3 * p3[0]
        )
        y = (
            mt**3 * p0[1]
            + 3 * mt**2 * t * p1[1]
            + 3 * mt * t**2 * p2[1]
            + t**3 * p3[1]
        )
        pts.append((x, y))
    return pts


def build_if_ligature_polygon() -> list[tuple[float, float]]:
    """Exact geometry of the canonical 1024x1024 P2-a connected `if` path."""
    pts: list[tuple[float, float]] = [(240.0, 414.0), (496.0, 414.0)]
    pts.extend(sample_quarter_arc(496.0, 402.0, 12.0, 90.0, 0.0))
    pts.append((508.0, 352.0))
    pts.extend(
        sample_cubic_bezier(
            (508.0, 352.0), (508.0, 236.0), (570.0, 186.0), (678.0, 186.0)
        )
    )
    pts.append((786.0, 186.0))
    pts.extend(sample_quarter_arc(786.0, 206.0, 20.0, -90.0, 0.0))
    pts.append((806.0, 296.0))
    pts.extend(sample_quarter_arc(786.0, 296.0, 20.0, 0.0, 90.0))
    pts.append((694.0, 316.0))
    pts.extend(
        sample_cubic_bezier(
            (694.0, 316.0), (662.0, 316.0), (652.0, 330.0), (652.0, 362.0)
        )
    )
    pts.append((652.0, 402.0))
    pts.extend(sample_quarter_arc(664.0, 402.0, 12.0, 180.0, 90.0))
    pts.append((752.0, 414.0))
    pts.extend(sample_quarter_arc(752.0, 440.0, 26.0, -90.0, 0.0))
    pts.append((778.0, 514.0))
    pts.extend(sample_quarter_arc(752.0, 514.0, 26.0, 0.0, 90.0))
    pts.append((664.0, 540.0))
    pts.extend(sample_quarter_arc(664.0, 552.0, 12.0, -90.0, -180.0))
    pts.append((652.0, 794.0))
    pts.extend(sample_quarter_arc(618.0, 794.0, 34.0, 0.0, 90.0))
    pts.append((542.0, 828.0))
    pts.extend(sample_quarter_arc(542.0, 794.0, 34.0, 90.0, 180.0))
    pts.append((508.0, 552.0))
    pts.extend(sample_quarter_arc(496.0, 552.0, 12.0, 0.0, -90.0))
    pts.append((408.0, 540.0))
    pts.extend(sample_quarter_arc(408.0, 552.0, 12.0, -90.0, -180.0))
    pts.append((396.0, 794.0))
    pts.extend(sample_quarter_arc(362.0, 794.0, 34.0, 0.0, 90.0))
    pts.append((286.0, 828.0))
    pts.extend(sample_quarter_arc(286.0, 794.0, 34.0, 90.0, 180.0))
    pts.append((252.0, 552.0))
    pts.extend(sample_quarter_arc(240.0, 552.0, 12.0, 0.0, -90.0))
    pts.extend(sample_quarter_arc(240.0, 514.0, 26.0, 90.0, 180.0))
    pts.append((214.0, 440.0))
    pts.extend(sample_quarter_arc(240.0, 440.0, 26.0, 180.0, 270.0))
    return pts


def render_tile_master(size: int) -> Image.Image:
    """Render opaque RGB 1024x1024-canonical brand tile at `size` x `size`."""
    hi = size * SUPERSAMPLE
    scale = hi / CANVAS_SIZE
    img = Image.new("RGB", (hi, hi), BRAND_PINK)
    draw = ImageDraw.Draw(img)

    # `i` dot circle: center (324, 263), radius 77
    cx, cy, r = 324.0 * scale, 263.0 * scale, 77.0 * scale
    draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=WHITE)

    # Connected `if` ligature
    poly = [(x * scale, y * scale) for x, y in build_if_ligature_polygon()]
    draw.polygon(poly, fill=WHITE)

    return img.resize((size, size), Image.Resampling.LANCZOS)


def render_launch_mark_master(size: int) -> Image.Image:
    """Render transparent RGBA tightly cropped & centered `#F25C8A` mark."""
    hi = size * SUPERSAMPLE
    # Glyph bounds: x in [214, 806] (w=592), y in [186, 828] (h=642)
    min_x, max_x = 214.0, 806.0
    min_y, max_y = 186.0, 828.0
    gw = max_x - min_x
    gh = max_y - min_y
    gcx = (min_x + max_x) / 2.0
    gcy = (min_y + max_y) / 2.0

    # Fit inside 84% of canvas height/width with balanced padding
    fit = (hi * 0.84) / max(gw, gh)
    tx = hi / 2.0 - gcx * fit
    ty = hi / 2.0 - gcy * fit

    img = Image.new("RGBA", (hi, hi), TRANSPARENT)
    draw = ImageDraw.Draw(img)
    fill = (*BRAND_PINK, 255)

    cx, cy, r = 324.0 * fit + tx, 263.0 * fit + ty, 77.0 * fit
    draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=fill)

    poly = [(x * fit + tx, y * fit + ty) for x, y in build_if_ligature_polygon()]
    draw.polygon(poly, fill=fill)

    return img.resize((size, size), Image.Resampling.LANCZOS)


def main() -> None:
    master_tile = render_tile_master(1024)
    master_launch = render_launch_mark_master(288)

    android_targets: list[tuple[str, int]] = [
        ("android/app/src/main/res/mipmap-mdpi/ic_launcher.png", 48),
        ("android/app/src/main/res/mipmap-hdpi/ic_launcher.png", 72),
        ("android/app/src/main/res/mipmap-xhdpi/ic_launcher.png", 96),
        ("android/app/src/main/res/mipmap-xxhdpi/ic_launcher.png", 144),
        ("android/app/src/main/res/mipmap-xxxhdpi/ic_launcher.png", 192),
    ]

    ios_app_icons: list[tuple[str, int]] = [
        ("ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@1x.png", 20),
        ("ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@2x.png", 40),
        ("ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-20x20@3x.png", 60),
        ("ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@1x.png", 29),
        ("ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@2x.png", 58),
        ("ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-29x29@3x.png", 87),
        ("ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@1x.png", 40),
        ("ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@2x.png", 80),
        ("ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-40x40@3x.png", 120),
        ("ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60@2x.png", 120),
        ("ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-60x60@3x.png", 180),
        ("ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-76x76@1x.png", 76),
        ("ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-76x76@2x.png", 152),
        ("ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-83.5x83.5@2x.png", 167),
        ("ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-1024x1024@1x.png", 1024),
    ]

    ios_launch_images: list[tuple[str, int]] = [
        ("ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage.png", 96),
        ("ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@2x.png", 192),
        ("ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage@3x.png", 288),
    ]

    for rel, size in android_targets + ios_app_icons:
        out_path = ROOT / rel
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out = (
            master_tile
            if size == 1024
            else master_tile.resize((size, size), Image.Resampling.LANCZOS)
        )
        assert out.mode == "RGB", f"Expected RGB mode for {rel}, got {out.mode}"
        out.save(out_path, format="PNG", optimize=True)
        print(f"wrote {rel} ({out.size[0]}x{out.size[1]} {out.mode})")

    for rel, size in ios_launch_images:
        out_path = ROOT / rel
        out_path.parent.mkdir(parents=True, exist_ok=True)
        out = (
            master_launch
            if size == 288
            else master_launch.resize((size, size), Image.Resampling.LANCZOS)
        )
        assert out.mode == "RGBA", f"Expected RGBA mode for {rel}, got {out.mode}"
        out.save(out_path, format="PNG", optimize=True)
        print(f"wrote {rel} ({out.size[0]}x{out.size[1]} {out.mode})")


if __name__ == "__main__":
    main()
