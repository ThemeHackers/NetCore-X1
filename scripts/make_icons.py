import math
import os
from PIL import Image, ImageDraw


def hex_points(cx, cy, r):
    pts = []
    for k in range(6):
        ang = math.radians(-90 + k * 60)
        pts.append((cx + r * math.cos(ang), cy + r * math.sin(ang)))
    return pts


def render_icon(size):
    scale = 4
    s = size * scale
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    pad = s * 0.04
    d.rectangle([pad, pad, s - pad, s - pad], fill=(12, 10, 9, 255), outline=(58, 53, 50, 255), width=max(1, int(s * 0.03)))

    cx = s / 2.0
    cy = s / 2.0
    outer = hex_points(cx, cy, s * 0.37)
    outer_in = hex_points(cx, cy, s * 0.332)
    inner = hex_points(cx, cy, s * 0.215)
    inner_in = hex_points(cx, cy, s * 0.194)

    d.polygon(outer, fill=(231, 229, 228, 255))
    d.polygon(outer_in, fill=(44, 39, 36, 255))

    spoke_w = max(2, int(s * 0.028))
    for o_pt, i_pt in zip(outer_in, inner):
        d.line([o_pt, i_pt], fill=(231, 229, 228, 235), width=spoke_w)

    d.polygon(inner, fill=(240, 171, 252, 235))
    d.polygon(inner_in, fill=(192, 38, 211, 255))

    return img.resize((size, size), Image.Resampling.LANCZOS)


def main():
    os.makedirs("web", exist_ok=True)
    master = render_icon(256)
    sizes = [(16, 16), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)]
    master.save(os.path.join("web", "favicon.ico"), format="ICO", sizes=sizes)
    apple = render_icon(180)
    apple.save(os.path.join("web", "apple-touch-icon.png"), format="PNG", optimize=True)
    print("generated web/favicon.ico and web/apple-touch-icon.png")


if __name__ == "__main__":
    main()
