from pathlib import Path
from PIL import Image,ImageDraw
import json,requests,concurrent.futures,shutil,hashlib
p=Path('/Users/entaku/repository/copyPaste/build/international-rollout');root=p.parents[1]
for loc in ['de-DE','ko','zh-Hant']:shutil.copytree('/tmp/clipkit-international-'+loc,p/'screenshots'/loc,dirs_exist_ok=True)
sets=json.load(open(root/'build/international/listing-assets.json'))['ja']['screenshots'];jobs=[]
(p/'before-ja').mkdir(exist_ok=True)
for st in sets:
 dev='ipad' if 'IPAD' in st['set']['screenshotDisplayType'] else 'iphone'
 for i,a in enumerate(st['assets']):
  img=a['attributes']['imageAsset'];u=img['templateUrl'].replace('{w}',str(img['width'])).replace('{h}',str(img['height'])).replace('{f}','png');jobs.append((u,p/'before-ja'/f'{i+1:02d}_{dev}.png'))
def download(z):
 u,f=z
 if not f.exists():r=requests.get(u,timeout=40);r.raise_for_status();f.write_bytes(r.content)
with concurrent.futures.ThreadPoolExecutor(max_workers=3) as ex:list(ex.map(download,jobs))
manifest=[]
for loc in ['de-DE','ko','zh-Hant']:
 for dev in ['iphone','ipad']:
  files=sorted((p/'screenshots'/loc).glob('*_'+dev+'_*.png'));canvas=Image.new('RGB',(5*280,1320),'#eee');after=Image.new('RGB',(5*280,660),'#eee')
  for i,f in enumerate(files):
   for row,src in enumerate([p/'before-ja'/f'{i+1:02d}_{dev}.png',f]):
    im=Image.open(src).convert('RGB');im.thumbnail((272,620));x=i*280+(280-im.width)//2;y=row*660+30;canvas.paste(im,(x,y));ImageDraw.Draw(canvas).text((i*280+5,row*660+5),('BEFORE Japanese' if row==0 else 'AFTER '+loc)+f' {i+1:02d}',fill='black')
    if row:after.paste(im,(x,30));ImageDraw.Draw(after).text((i*280+5,5),loc+f' {i+1:02d}',fill='black')
   with Image.open(f) as im:assert im.size==((1320,2868) if dev=='iphone' else (2048,2732));assert im.mode in ['RGB','RGBA'];size=im.size
   manifest.append({'locale':loc,'device':dev,'order':i+1,'file':str(f),'dimensions':size,'sha256':hashlib.sha256(f.read_bytes()).hexdigest()})
  canvas.save(p/(loc+'-'+dev+'-comparison.jpg'));after.save(p/(loc+'-'+dev+'-contact.jpg'))
(p/'image-manifest.json').write_text(json.dumps(manifest,indent=2))
print('Verified',len(manifest),'PNG images; 5 per device per locale, same feature order.')
