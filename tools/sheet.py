from PIL import Image,ImageDraw,ImageFont
import glob,sys,os
from pathlib import Path
src,dest,w,cols=sys.argv[1:]
w=int(w);cols=int(cols)
files=sorted(glob.glob(src))
if not files:sys.exit("No matching plates")
h=int(w*Image.open(files[0]).height/Image.open(files[0]).width)
result=Image.new('RGB',(cols*w,((len(files)+cols-1)//cols)*(h+24)),'#112532')
d=ImageDraw.Draw(result)
font=ImageFont.truetype(str(Path(__file__).resolve().parents[1]/'game/ui/manrope.ttf'),14)
for i,f in enumerate(files):
 im=Image.open(f).convert('RGB')
 r,c=divmod(i,cols)
 result.paste(im.resize((w,h)),(c*w,r*(h+24)))
 d.text((c*w+8,r*(h+24)+h+1),os.path.basename(f).split('.')[0],fill='#eee7c4',font=font)
result.save(dest,quality=92)
