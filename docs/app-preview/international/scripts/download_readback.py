import sys,json,pathlib,requests,concurrent.futures
from PIL import Image,ImageOps,ImageDraw
sys.path.insert(0,'build/international-release');from asc_client import api
out=pathlib.Path('build/international-release');folder=out/'readback-images';folder.mkdir(exist_ok=True)
new={x['locale']:x for x in json.load(open(out/'readback-localizations.json'))}
items=[]
for loc in ['de-DE','ko','zh-Hant']:
 for device,display in [('iphone','APP_IPHONE_67'),('ipad','APP_IPAD_PRO_3GEN_129')]:
  for i,x in enumerate(new[loc]['screenshots'][display],1):items.append((loc,device,i,x['attributes']['imageAsset']))
def download(t):
 loc,device,i,a=t;url=a['templateUrl'].replace('{w}',str(a['width'])).replace('{h}',str(a['height'])).replace('{f}','png');r=requests.get(url,timeout=60);r.raise_for_status();p=folder/f'{loc}-{device}-{i}.png';p.write_bytes(r.content);return str(p)
with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:files=list(pool.map(download,items))
for loc in ['de-DE','ko','zh-Hant']:
 for device in ['iphone','ipad']:
  sheet=Image.new('RGB',(1400,660),'#eeeeee');d=ImageDraw.Draw(sheet)
  for i in range(1,6):
   p=folder/f'{loc}-{device}-{i}.png';im=Image.open(p);im.thumbnail((272,600));sheet.paste(im,(280*(i-1),30));d.text((280*(i-1)+4,7),f'{loc} {device} {i}',fill='black')
  sheet.save(out/f'asc-{loc}-{device}-contact.jpg')
vid=json.load(open(out/'uploaded-video.json'))['id'];v=api('GET','/appAssetLibraryVideos/'+vid)['data'];v['attributes'].pop('uploadOperations',None);(out/'video-final.json').write_text(json.dumps(v,indent=2));a=v['attributes'];print('video',a['state'],'timecode',a['previewFrameTimeCode'],'poster',a['previewFrameImage']['state'],flush=True)
assert a['state']=='PREPARE_FOR_SUBMISSION';assert a['previewFrameTimeCode']=='00:00:19:00';assert a['previewFrameImage']['state']['state']=='COMPLETE'
im=a['previewFrameImage']['image'];url=im['templateUrl'].replace('{w}',str(im['width'])).replace('{h}',str(im['height'])).replace('{f}','png');r=requests.get(url,timeout=60);r.raise_for_status();(out/'asc-poster.png').write_bytes(r.content)
print('Downloaded all 30 processed images and 19-second ASC poster',flush=True)
