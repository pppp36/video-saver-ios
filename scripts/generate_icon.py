import numpy as np
from PIL import Image, ImageDraw

SIZE = 1024
SS = 2  # supersample factor

W = H = SIZE * SS

# diagonal gradient: violet -> cyan
c1 = np.array([0x7C, 0x5C, 0xFC], dtype=np.float64)
c2 = np.array([0x34, 0xC7, 0xFF], dtype=np.float64)

yy, xx = np.mgrid[0:H, 0:W]
t = ((xx + yy) / (2 * (W - 1)))
t = np.clip(t, 0.0, 1.0)[..., None]
arr = c1 * (1 - t) + c2 * t

# subtle top-left highlight glow
dx = (xx - 0.30 * W) / W
dy = (yy - 0.22 * H) / H
glow = np.clip(1.0 - np.sqrt(dx * dx + dy * dy) * 2.2, 0.0, 1.0)
arr = arr + glow[..., None] * 26.0

# subtle bottom-right darkening for depth
dx2 = (xx - 0.82 * W) / W
dy2 = (yy - 0.85 * H) / H
shade = np.clip(1.0 - np.sqrt(dx2 * dx2 + dy2 * dy2) * 2.6, 0.0, 1.0)
arr = arr - shade[..., None] * 30.0

arr = np.clip(arr, 0, 255).astype(np.uint8)
img = Image.fromarray(arr, "RGB")
draw = ImageDraw.Draw(img)

white = (255, 255, 255, 255)

def rounded_rect(xy, radius, fill):
    draw.rounded_rectangle(xy, radius=radius, fill=fill)

def line(xy, width, fill):
    draw.line(xy, fill=fill, width=width)

# --- glyph: arrow.down.to.line ---
u = SS  # unit
cx = W // 2

# tray (rounded bar)
tray_top = int(0.70 * H)
tray_bot = int(0.735 * H)
tray_x0 = int(0.335 * W)
tray_x1 = int(0.665 * W)
rounded_rect((tray_x0, tray_top, tray_x1, tray_bot), radius=(tray_bot - tray_top) // 2, fill=white)

# arrow shaft
shaft_top = int(0.30 * H)
shaft_bot = int(0.585 * H)
shaft_w = int(0.062 * W)
rounded_rect((cx - shaft_w // 2, shaft_top, cx + shaft_w // 2, shaft_bot), radius=shaft_w // 2, fill=white)

# arrow head (downward triangle)
head_tip = int(0.665 * H)
head_base_y = int(0.545 * H)
head_half = int(0.125 * W)
draw.polygon([(cx, head_tip), (cx - head_half, head_base_y), (cx + head_half, head_base_y)], fill=white)

# downscale
img = img.resize((SIZE, SIZE), Image.LANCZOS)
out = "VideoSaver/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png"
img.save(out, "PNG")
print("saved", out)
