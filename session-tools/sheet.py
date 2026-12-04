import sys, glob
from PIL import Image, ImageDraw
src, out, cols, width = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
picks = sys.argv[5:]
files = sorted(glob.glob(src + "/*.png"))
if picks: files = [files[int(i)] for i in picks if int(i) < len(files)]
tiles = []
for f in files:
    im = Image.open(f).convert("RGB"); h = int(im.height * width / im.width); im = im.resize((width, h))
    ImageDraw.Draw(im).text((6, 4), f.split("/")[-1][-9:-4], fill=(255, 255, 0)); tiles.append(im)
rows = (len(tiles) + cols - 1) // cols
sheet = Image.new("RGB", (cols * width, rows * tiles[0].height))
for i, t in enumerate(tiles): sheet.paste(t, ((i % cols) * width, (i // cols) * t.height))
sheet.save(out); print(out, sheet.size, len(tiles))
