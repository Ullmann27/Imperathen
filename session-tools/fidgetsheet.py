import sys
from PIL import Image
d,who=sys.argv[1],sys.argv[2]
kinds=["look_left","nose","arm","look_right","neck","knee"]
sheet=Image.new("RGB",(6*300,2*400))
for i,k in enumerate(kinds):
    for j,v in enumerate(["front","side"]):
        im=Image.open(f"{d}/{who}_{k}_{v}.png").convert("RGB").resize((300,400))
        sheet.paste(im,(i*300,j*400))
sheet.save(f"{d}/{who}_sheet.jpg",quality=90)
