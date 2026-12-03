import sys,requests,json,pathlib,concurrent.futures,hashlib
sys.path.insert(0,'/Users/entaku/repository/memo/scripts');from get_appstore_analytics import get_headers,BASE_URL
out=pathlib.Path('build/international-release');h=get_headers()
def get(path):
 r=requests.get(BASE_URL+path,headers=h,timeout=60);r.raise_for_status();return r.json()['data']
def snapshot(loc):
 locale=loc['attributes']['locale'];lid=loc['id'];result={'locale':locale,'screenshots':{},'previews':{}}
 for typ,key,child,display in [('appScreenshotSets','screenshots','appScreenshots','screenshotDisplayType'),('appPreviewSets','previews','appPreviews','previewType')]:
  for st in get('/appStoreVersionLocalizations/'+lid+'/'+typ+'?limit=200'):
   result[key][st['attributes'][display]]=[{'id':d['id'],'attributes':{k:v for k,v in d['attributes'].items() if k!='uploadOperations'}} for d in get('/'+typ+'/'+st['id']+'/'+child+'?limit=200')]
 return result
for which in ['live-localizations','localizations']:
 locs=json.load(open(out/(which+'.json')))['data']
 with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:data=list(pool.map(snapshot,locs))
 (out/('readback-'+which+'.json')).write_text(json.dumps(data,ensure_ascii=False,indent=2));print(which,len(data),flush=True)
live={x['locale']:x for x in json.load(open(out/'readback-live-localizations.json'))};new={x['locale']:x for x in json.load(open(out/'readback-localizations.json'))}
def signature(values):return {k:[(x['attributes'].get('fileName'),x['attributes'].get('sourceFileChecksum')) for x in v] for k,v in values.items()}
for locale in new:
 if locale not in ['de-DE','ko','zh-Hant']:assert signature(live[locale]['screenshots'])==signature(new[locale]['screenshots']),locale
 if locale!='en-US':assert signature(live[locale]['previews'])==signature(new[locale]['previews']),locale
for locale in ['de-DE','ko','zh-Hant']:
 for display in ['APP_IPHONE_67','APP_IPAD_PRO_3GEN_129']:
  values=new[locale]['screenshots'][display];assert len(values)==5
  assert [v['attributes']['fileName'][:2] for v in values]==['01','02','03','04','05']
  for v in values:assert v['attributes']['assetDeliveryState']['state']=='COMPLETE',v
v=new['en-US']['previews']['IPHONE_67'];assert len(v)==1
print('Preserved all non-target locale media, 30 images complete and ordered; video:',v[0]['attributes'],flush=True)
(out/'preservation.json').write_text(json.dumps({'non_target_screenshots_unchanged':True,'non_target_previews_unchanged':True,'all_30_images_complete_ordered':True,'video':v[0]},indent=2))
