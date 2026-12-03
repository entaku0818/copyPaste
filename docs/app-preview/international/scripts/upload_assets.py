import sys,requests,json,pathlib,hashlib,time
sys.path.insert(0,'/Users/entaku/repository/memo/scripts')
from get_appstore_analytics import get_headers,BASE_URL
out=pathlib.Path('build/international-release');root=pathlib.Path.cwd(); h=get_headers()
def api(method,path,payload=None):
 r=requests.request(method,BASE_URL+path,headers=h,json=payload,timeout=60)
 if not r.ok: print(method,path,r.status_code,r.text[:1800],flush=True);r.raise_for_status()
 return r.json() if r.content else {}
def rel(t,i):return {'data':{'type':t,'id':i}}
vid=json.load(open(out/'new-version.json'))['id']; version=api('GET','/appStoreVersions/'+vid)['data'];assert version['attributes']['releaseType']=='MANUAL'
locs={d['attributes']['locale']:d['id'] for d in json.load(open(out/'localizations.json'))['data']}
manifest=json.load(open(root/'build/international-rollout/image-manifest.json')); statefile=out/'uploaded-assets.json'; done=json.load(open(statefile)) if statefile.exists() else []
for locale in ['de-DE','ko','zh-Hant']:
 sets=api('GET','/appStoreVersionLocalizations/'+locs[locale]+'/appScreenshotSets?limit=200')['data']
 for device,display in [('iphone','APP_IPHONE_67'),('ipad','APP_IPAD_PRO_3GEN_129')]:
  found=[d for d in sets if d['attributes']['screenshotDisplayType']==display]
  if found:st=found[0]
  else:st=api('POST','/appScreenshotSets',{'data':{'type':'appScreenshotSets','attributes':{'screenshotDisplayType':display},'relationships':{'appStoreVersionLocalization':rel('appStoreVersionLocalizations',locs[locale])}}})['data']
  existing=api('GET','/appScreenshotSets/'+st['id']+'/appScreenshots?limit=200')['data']
  for item in [x for x in manifest if x['locale']==locale and x['device']==device]:
   file=pathlib.Path(item['file']); assert hashlib.sha256(file.read_bytes()).hexdigest()==item['sha256']
   matches=[d for d in existing if d['attributes']['fileName']==file.name]
   if matches:d=matches[0];print('reuse',locale,file.name,d['id'],flush=True)
   else:
    assert len(existing)<5, 'Do not replace unrelated assets'
    d=api('POST','/appScreenshots',{'data':{'type':'appScreenshots','attributes':{'fileName':file.name,'fileSize':file.stat().st_size},'relationships':{'appScreenshotSet':rel('appScreenshotSets',st['id'])}}})['data']
    for op in d['attributes']['uploadOperations']:
     with file.open('rb') as f:f.seek(op['offset']);part=f.read(op['length'])
     rr=requests.request(op['method'],op['url'],headers={x['name']:x['value'] for x in op['requestHeaders']},data=part,timeout=120);rr.raise_for_status()
    d=api('PATCH','/appScreenshots/'+d['id'],{'data':{'type':'appScreenshots','id':d['id'],'attributes':{'uploaded':True,'sourceFileChecksum':hashlib.md5(file.read_bytes()).hexdigest()}}})['data']
    existing.append(d)
   clean={'locale':locale,'device':device,'order':item['order'],'set_id':st['id'],'id':d['id'],'filename':file.name,'source_sha256':item['sha256'],'attributes':{k:v for k,v in d['attributes'].items() if k!='uploadOperations'}}
   done=[x for x in done if x['id']!=d['id']]+[clean];statefile.write_text(json.dumps(done,ensure_ascii=False,indent=2));print('image',locale,device,item['order'],d['id'],flush=True)
  order=sorted([x for x in done if x['set_id']==st['id']],key=lambda x:x['order']);assert len(order)==5
  api('PATCH','/appScreenshotSets/'+st['id']+'/relationships/appScreenshots',{'data':[{'type':'appScreenshots','id':x['id']} for x in order]})
# Only en-US iPhone video, leaving all other locale previews unchanged.
sets=api('GET','/appStoreVersionLocalizations/'+locs['en-US']+'/appPreviewSets?limit=200')['data'];found=[d for d in sets if d['attributes']['previewType']=='IPHONE_67']
if found:st=found[0]
else:st=api('POST','/appPreviewSets',{'data':{'type':'appPreviewSets','attributes':{'previewType':'IPHONE_67'},'relationships':{'appStoreVersionLocalization':rel('appStoreVersionLocalizations',locs['en-US'])}}})['data']
file=root/'build/international-rollout/en-US/ClipKit-AppPreview-en-US.mp4';expected=json.load(open(root/'build/international-rollout/en-US/validation.json'))['sha256'];assert hashlib.sha256(file.read_bytes()).hexdigest()==expected
existing=api('GET','/appPreviewSets/'+st['id']+'/appPreviews?limit=200')['data'];matches=[d for d in existing if d['attributes']['fileName']==file.name]
if matches:d=matches[0]
else:
 assert not existing,'Do not replace unrelated video'
 d=api('POST','/appPreviews',{'data':{'type':'appPreviews','attributes':{'fileName':file.name,'fileSize':file.stat().st_size,'mimeType':'video/mp4','previewFrameTimeCode':'00:00:19:00'},'relationships':{'appPreviewSet':rel('appPreviewSets',st['id'])}}})['data']
 for op in d['attributes']['uploadOperations']:
  with file.open('rb') as f:f.seek(op['offset']);part=f.read(op['length'])
  rr=requests.request(op['method'],op['url'],headers={x['name']:x['value'] for x in op['requestHeaders']},data=part,timeout=120);rr.raise_for_status()
 d=api('PATCH','/appPreviews/'+d['id'],{'data':{'type':'appPreviews','id':d['id'],'attributes':{'uploaded':True,'sourceFileChecksum':hashlib.md5(file.read_bytes()).hexdigest(),'previewFrameTimeCode':'00:00:19:00'}}})['data']
clean={'id':d['id'],'set_id':st['id'],'source_sha256':expected,'attributes':{k:v for k,v in d['attributes'].items() if k!='uploadOperations'}};(out/'uploaded-video.json').write_text(json.dumps(clean,indent=2));print('video',d['id'],flush=True)
