"""Render the PocketSky 1024x1024 App Icon: a glowing isometric 3D diorama island under twilight clouds."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter


def draw_icon(size: int = 1024) -> Image.Image:
    # 1. Deep twilight indigo-to-violet vertical sky gradient
    img = Image.new("RGBA", (size, size), (14, 18, 42, 255))
    px = img.load()
    top = (15, 22, 56)
    mid = (36, 38, 86)
    bot = (78, 56, 118)
    for y in range(size):
        t = y / (size - 1)
        if t < 0.55:
            f = t / 0.55
            c = tuple(int(top[i] + (mid[i] - top[i]) * f) for i in range(3))
        else:
            f = (t - 0.55) / 0.45
            c = tuple(int(mid[i] + (bot[i] - mid[i]) * f) for i in range(3))
        for x in range(size):
            px[x, y] = (c[0], c[1], c[2], 255)

    # 2. Soft ambient glow halo behind the floating diorama
    glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse((190, 250, 834, 820), fill=(116, 148, 255, 78))
    gd.ellipse((320, 310, 740, 680), fill=(255, 118, 178, 88))
    gd.ellipse((430, 410, 760, 710), fill=(255, 182, 92, 90))
    glow = glow.filter(ImageFilter.GaussianBlur(radius=76))
    img = Image.alpha_composite(img, glow)

    draw = ImageDraw.Draw(img)

    # Helper for crisp isometric projection centered at (512, 620)
    cx, cy = 512.0, 635.0
    ux, uy = 190.0, 96.0   # +X axis (down-right)
    vx, vy = -190.0, 96.0  # +Z axis (down-left)
    hz = 195.0             # +Y axis (up)

    def iso(x: float, y: float, z: float):
        return (cx + x * ux + z * vx, cy + x * uy + z * vy - y * hz)

    def draw_iso_box(x0, y0, z0, x1, y1, z1, col_top, col_left, col_right):
        # Top face (y1)
        top_poly = [iso(x0, y1, z0), iso(x1, y1, z0), iso(x1, y1, z1), iso(x0, y1, z1)]
        # Right-front face (x1)
        right_poly = [iso(x1, y1, z0), iso(x1, y1, z1), iso(x1, y0, z1), iso(x1, y0, z0)]
        # Left-front face (z1)
        left_poly = [iso(x0, y1, z1), iso(x1, y1, z1), iso(x1, y0, z1), iso(x0, y0, z1)]
        draw.polygon(left_poly, fill=col_left)
        draw.polygon(right_poly, fill=col_right)
        draw.polygon(top_poly, fill=col_top)

    # 3. Subtle stars & diagonal rain streaks in upper sky
    for sx, sy, sr in [(175, 165, 5), (275, 120, 4), (820, 170, 5), (745, 115, 4), (885, 290, 4), (140, 310, 4)]:
        draw.ellipse((sx - sr, sy - sr, sx + sr, sy + sr), fill=(240, 246, 255, 210))

    # 4. Floating Diorama Base Slab (chamfered double-tier plinth)
    draw_iso_box(-1.05, -0.52, -1.05, 1.05, -0.26, 1.05, (28, 34, 58, 255), (18, 22, 38, 255), (12, 15, 28, 255))
    draw_iso_box(-1.18, -0.28, -1.18, 1.18, 0.0, 1.18, (46, 54, 84, 255), (30, 36, 58, 255), (20, 24, 42, 255))

    # Crisp glowing street crosswalk accents on slab top
    for i in range(4):
        z_s = 0.25 + i * 0.18
        p = [iso(0.18, 0.01, z_s), iso(0.56, 0.01, z_s), iso(0.56, 0.01, z_s + 0.08), iso(0.18, 0.01, z_s + 0.08)]
        draw.polygon(p, fill=(224, 232, 248, 215))

    # 5. Tall Neon Corner Building (back-left)
    draw_iso_box(-0.98, 0.0, -0.98, 0.08, 1.38, 0.05, (68, 76, 114, 255), (44, 50, 78, 255), (56, 63, 98, 255))

    # Lit warm/pink/cyan windows on the right face (x = 0.08) and left face (z = 0.05)
    win_cols = [(255, 224, 148, 255), (255, 118, 178, 255), (112, 226, 255, 255), (255, 190, 110, 255)]
    for r in range(4):
        for c in range(3):
            y_b = 0.22 + r * 0.27
            z_b = -0.82 + c * 0.27
            col = win_cols[(r * 3 + c) % len(win_cols)]
            wpoly = [iso(0.09, y_b + 0.16, z_b), iso(0.09, y_b + 0.16, z_b + 0.17), iso(0.09, y_b, z_b + 0.17), iso(0.09, y_b, z_b)]
            draw.polygon(wpoly, fill=col)

            x_b = -0.84 + c * 0.28
            col2 = win_cols[(r * 2 + c + 1) % len(win_cols)]
            wpoly2 = [iso(x_b, y_b + 0.16, 0.06), iso(x_b + 0.17, y_b + 0.16, 0.06), iso(x_b + 0.17, y_b, 0.06), iso(x_b, y_b, 0.06)]
            draw.polygon(wpoly2, fill=col2)

    # Rooftop glowing neon pink billboard
    draw_iso_box(-0.72, 1.38, -0.18, -0.04, 1.72, -0.08, (255, 115, 185, 255), (255, 78, 162, 255), (220, 48, 132, 255))

    # 6. Cozy Warm Glowing Corner Cafe / Cabin (front-left)
    draw_iso_box(-0.92, 0.0, 0.24, -0.05, 0.56, 0.96, (108, 74, 58, 255), (76, 52, 40, 255), (94, 64, 48, 255))
    # Glowing amber shopfront window
    shop_poly = [iso(-0.04, 0.42, 0.36), iso(-0.04, 0.42, 0.84), iso(-0.04, 0.10, 0.84), iso(-0.04, 0.10, 0.36)]
    draw.polygon(shop_poly, fill=(255, 198, 96, 255))
    # Pitched snow/slate roof peak
    apex = iso(-0.48, 0.96, 0.60)
    r_front = [apex, iso(-0.02, 0.56, 0.22), iso(-0.02, 0.56, 0.98)]
    r_left = [apex, iso(-0.94, 0.56, 0.98), iso(-0.02, 0.56, 0.98)]
    draw.polygon(r_left, fill=(44, 54, 82, 255))
    draw.polygon(r_front, fill=(64, 78, 114, 255))

    # 7. Bright Cyan Glowing Vending Cube + Red Lighthouse Accent (back-right)
    draw_iso_box(0.32, 0.0, -0.92, 0.92, 0.72, -0.32, (238, 242, 250, 255), (218, 66, 62, 255), (242, 238, 230, 255))
    # Glowing golden lighthouse beacon on top!
    draw_iso_box(0.46, 0.72, -0.78, 0.78, 0.98, -0.46, (255, 250, 210, 255), (255, 224, 128, 255), (255, 238, 168, 255))

    # 8. Soft Floating Puffy 3D-Styled Cloud hovering above the diorama
    cloud_layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    cd = ImageDraw.Draw(cloud_layer)
    cloud_fill = (224, 234, 255, 238)
    cloud_shadow = (158, 174, 222, 220)
    # Shadow underside
    cd.ellipse((530, 250, 810, 355), fill=cloud_shadow)
    # Puffs
    cd.ellipse((530, 220, 680, 345), fill=cloud_fill)
    cd.ellipse((610, 175, 765, 330), fill=cloud_fill)
    cd.ellipse((700, 225, 825, 340), fill=cloud_fill)
    img = Image.alpha_composite(img, cloud_layer)

    # 9. Crisp glowing neon bloom pass over windows & beacon
    bloom = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bd = ImageDraw.Draw(bloom)
    bx, by = iso(0.62, 0.85, -0.62)
    bd.ellipse((bx - 95, by - 95, bx + 95, by + 95), fill=(255, 232, 130, 135))
    nx, ny = iso(-0.35, 1.55, -0.10)
    bd.ellipse((nx - 110, ny - 90, nx + 110, ny + 90), fill=(255, 86, 168, 125))
    wx, wy = iso(-0.05, 0.28, 0.60)
    bd.ellipse((wx - 90, wy - 80, wx + 90, wy + 80), fill=(255, 178, 72, 115))
    bloom = bloom.filter(ImageFilter.GaussianBlur(radius=42))
    img = Image.alpha_composite(img, bloom)

    # Diagonal soft rain streaks
    rain_layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    rd = ImageDraw.Draw(rain_layer)
    for rx, ry, rlen in [(225, 215, 70), (315, 185, 85), (430, 165, 65), (765, 365, 80), (835, 425, 65), (205, 435, 65)]:
        rd.line((rx, ry, rx - rlen * 0.25, ry + rlen), fill=(182, 218, 255, 145), width=6)
    img = Image.alpha_composite(img, rain_layer)

    return img.convert("RGB")


def main():
    dest = Path(__file__).resolve().parents[1] / "PocketSky" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"
    dest.parent.mkdir(parents=True, exist_ok=True)
    icon = draw_icon(1024)
    icon.save(dest, format="PNG", optimize=True)
    print(f"Wrote {dest} ({dest.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
