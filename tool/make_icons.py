"""One-shot generator for launcher icon assets from joker_launcher.png.

Produces three files consumed by flutter_launcher_icons:
  - assets/brand/joker_launcher_source.png       (1024x1024 crop of source)
  - assets/brand/joker_launcher_foreground.png   (1024x1024 with 66% safe zone)
  - assets/brand/joker_launcher_background.png   (1024x1024 full-bleed gradient)
"""
from PIL import Image, ImageDraw, ImageFilter

SRC = "D:/flutter_proj/JOKER_Joker_Hat/assets/brand/joker_launcher.png"
OUT_SOURCE = "D:/flutter_proj/JOKER_Joker_Hat/assets/brand/joker_launcher_source.png"
OUT_FG = "D:/flutter_proj/JOKER_Joker_Hat/assets/brand/joker_launcher_foreground.png"
OUT_BG = "D:/flutter_proj/JOKER_Joker_Hat/assets/brand/joker_launcher_background.png"

TARGET = 1024
SAFE_FRACTION = 0.66


def prepare_source() -> Image.Image:
    img = Image.open(SRC).convert("RGBA")
    side = min(img.width, img.height)
    left = (img.width - side) // 2
    top = (img.height - side) // 2
    img = img.crop((left, top, left + side, top + side))
    img = img.resize((TARGET, TARGET), Image.LANCZOS)
    img.save(OUT_SOURCE)
    return img


def build_foreground(src: Image.Image) -> None:
    fg = Image.new("RGBA", (TARGET, TARGET), (0, 0, 0, 0))
    inner = int(TARGET * SAFE_FRACTION)
    resized = src.resize((inner, inner), Image.LANCZOS)
    off = (TARGET - inner) // 2
    fg.paste(resized, (off, off), resized)
    fg.save(OUT_FG)


def build_background() -> None:
    """A warm ember gradient background."""
    bg = Image.new("RGBA", (TARGET, TARGET), (0, 0, 0, 255))
    center = TARGET // 2
    d = ImageDraw.Draw(bg)
    steps = 220
    for i in range(steps, 0, -1):
        t = i / steps
        r = int(TARGET * 0.75 * t) + 20
        red = 230 + int(20 * (1 - t))
        green = 40 + int(80 * (1 - t))
        blue = 10 + int(30 * (1 - t))
        d.ellipse(
            (center - r, center - r, center + r, center + r),
            fill=(red, green, blue, 255),
        )
    bg = bg.filter(ImageFilter.GaussianBlur(radius=6))
    bg.save(OUT_BG)


def main() -> None:
    src = prepare_source()
    build_foreground(src)
    build_background()
    print("Icons generated:")
    print(f"  source     -> {OUT_SOURCE}")
    print(f"  foreground -> {OUT_FG}")
    print(f"  background -> {OUT_BG}")


if __name__ == "__main__":
    main()
