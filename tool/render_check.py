"""Render-check for gray-mode screens.

Overlays the button geometry from `offline_masque.dart` and
`notify_offer_masque.dart` onto the actual screen artwork so the
composition can be inspected visually WITHOUT installing on device.

Outputs to `tool/preview/render/*.png`.

The device viewports are picked to bracket the common on-device
aspect ratios:
  • 1080x2400 (Pixel 6, S23)  — portrait
  • 2400x1080 (rotated Pixel 6) — landscape
  • 1440x3120 (S23 Ultra)     — ultra-tall portrait
  • 3120x1440 (rotated Ultra) — ultra-wide landscape
"""

from __future__ import annotations

import os
from dataclasses import dataclass

from PIL import Image, ImageDraw, ImageFont

BASE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
STAGE = os.path.join(BASE, "assets", "jhat_stage_pack")
OUT = os.path.join(BASE, "tool", "preview", "render")
os.makedirs(OUT, exist_ok=True)


@dataclass
class Viewport:
    name: str
    w: int
    h: int

    @property
    def landscape(self) -> bool:
        return self.w > self.h


VIEWPORTS = [
    Viewport("pixel6_p", 1080, 2400),
    Viewport("pixel6_l", 2400, 1080),
    Viewport("s23ultra_p", 1440, 3120),
    Viewport("s23ultra_l", 3120, 1440),
]


def load_font(size: int) -> ImageFont.FreeTypeFont:
    for candidate in (
        r"C:\Windows\Fonts\segoeuib.ttf",
        r"C:\Windows\Fonts\arialbd.ttf",
        r"C:\Windows\Fonts\arial.ttf",
    ):
        if os.path.exists(candidate):
            return ImageFont.truetype(candidate, size)
    return ImageFont.load_default()


def cover_paste(bg_path: str, vp: Viewport) -> Image.Image:
    src = Image.open(bg_path).convert("RGBA")
    sw, sh = src.size
    scale = max(vp.w / sw, vp.h / sh)
    nw, nh = int(sw * scale + 0.5), int(sh * scale + 0.5)
    scaled = src.resize((nw, nh), Image.LANCZOS)
    x = (nw - vp.w) // 2
    y = (nh - vp.h) // 2
    return scaled.crop((x, y, x + vp.w, y + vp.h))


def vignette(canvas: Image.Image) -> None:
    # Approximate the DecoratedBox gradient used at the bottom of the
    # gray-mode screens (transparent → #B3000000).
    w, h = canvas.size
    grad = Image.new("RGBA", (1, h), (0, 0, 0, 0))
    for y in range(h):
        t = max(0.0, (y / h - 0.5) * 2.0)  # linear from center down
        a = int(0xB3 * t)
        grad.putpixel((0, y), (0, 0, 0, a))
    canvas.alpha_composite(grad.resize((w, h)))


def pill(
    draw: ImageDraw.ImageDraw,
    x: int,
    y: int,
    w: int,
    h: int,
    label: str,
    ghost: bool = False,
    font_size: int = 22,
) -> None:
    r = h // 2
    if ghost:
        fill = (0, 0, 0, 0x00)
        border = (255, 233, 150, 220)
    else:
        # Gold-ish "primary" pill.
        fill = (255, 190, 60, 255)
        border = (255, 235, 170, 255)
    draw.rounded_rectangle(
        (x, y, x + w, y + h), radius=r, fill=fill, outline=border, width=3,
    )
    font = load_font(font_size)
    tw = draw.textlength(label, font=font)
    tx = x + (w - tw) // 2
    ty = y + (h - font_size) // 2 - 2
    text_color = (255, 233, 150, 255) if ghost else (60, 25, 0, 255)
    draw.text((tx, ty), label, font=font, fill=text_color)


def render_offline(bg_path: str, vp: Viewport) -> Image.Image:
    canvas = cover_paste(bg_path, vp)
    vignette(canvas)
    draw = ImageDraw.Draw(canvas)

    if vp.landscape:
        button_w = int(vp.w * 0.35)
        button_h = 56 * (vp.w // 1080)  # rough dp→px @xxhdpi
        bottom = int(vp.h * 0.10)
    else:
        button_w = int(min(max(vp.w * 0.72, 220 * 3), 420 * 3))
        button_h = 60 * (vp.w // 1080 + 1)
        bottom = int(vp.h * 0.07)

    x = (vp.w - button_w) // 2
    y = vp.h - bottom - button_h
    pill(draw, x, y, button_w, button_h, "Retry")
    return canvas


def render_notify(bg_path: str, vp: Viewport) -> Image.Image:
    canvas = cover_paste(bg_path, vp)
    vignette(canvas)
    draw = ImageDraw.Draw(canvas)

    if vp.landscape:
        button_w = int(min(max(vp.w * 0.30, 200 * 3), 340 * 3))
        button_h = 50 * (vp.w // 1080)
        bottom = int(vp.h * 0.08)
        gap = 18 * (vp.w // 1080)
        row_w = button_w * 2 + gap
        x0 = (vp.w - row_w) // 2
        y = vp.h - bottom - button_h
        pill(draw, x0, y, button_w, button_h, "Accept")
        pill(draw, x0 + button_w + gap, y, button_w, button_h, "Skip", ghost=True)
    else:
        pad_h = int(vp.w * 0.09)
        button_w = vp.w - 2 * pad_h
        button_h = 60 * (vp.w // 1080 + 1)
        spacer = 14 * (vp.w // 1080 + 1)
        bottom = int(vp.h * 0.055)
        y2 = vp.h - bottom - button_h
        y1 = y2 - spacer - button_h
        pill(draw, pad_h, y1, button_w, button_h, "Accept")
        pill(draw, pad_h, y2, button_w, button_h, "Skip", ghost=True)
    return canvas


def main() -> None:
    for vp in VIEWPORTS:
        bg_wifi = os.path.join(
            STAGE, "Horizontal_NoWifi.webp" if vp.landscape else "Vertical_NoWifi.webp",
        )
        bg_notif = os.path.join(
            STAGE, "Horizontal_Notification.webp" if vp.landscape else "Vertical_Notification.webp",
        )

        offl = render_offline(bg_wifi, vp)
        offl.save(os.path.join(OUT, f"offline_{vp.name}.png"))

        notf = render_notify(bg_notif, vp)
        notf.save(os.path.join(OUT, f"notify_{vp.name}.png"))

        print(f"ok — {vp.name}")


if __name__ == "__main__":
    main()
