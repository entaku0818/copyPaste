"""Submit only the 31 approved source assets, never an app version or publication."""
import pathlib,json,sys
sys.path.insert(0,'build/international-release');from asc_client import api
p=pathlib.Path('build/international-release');vid=json.load(open(p/'new-version.json'))['id'];v=api('GET','/appStoreVersions/'+vid)['data'];assert v['attributes']['releaseType']=='MANUAL';assert v['attributes']['appStoreState']=='PREPARE_FOR_SUBMISSION'
images=json.load(open(p/'uploaded-assets.json'));video=json.load(open(p/'uploaded-video.json'));assert len(images)==30
owned={x['id']:x for x in api('GET','/appAssetLibraries/6759832862/images?limit=200')['data']}
assert {x['id'] for x in images}<=set(owned)
for x in images:
 d=owned[x['id']];assert d['attributes']['fileName']==x['filename'];assert d['attributes']['state']=='PREPARE_FOR_SUBMISSION'
videos={x['id']:x for x in api('GET','/appAssetLibraries/6759832862/videos?limit=200')['data']};assert video['id'] in videos;assert videos[video['id']]['attributes']['state']=='PREPARE_FOR_SUBMISSION'
assert videos[video['id']]['attributes']['previewFrameTimeCode']=='00:00:19:00'
# Use a new standalone draft; never amend another submission or existing PPO.
statefile=p/'asset-review-draft.json'
if statefile.exists():sid=json.load(open(statefile))['id']
else:
 d=api('POST','/reviewSubmissions',{'data':{'type':'reviewSubmissions','attributes':{'platform':'IOS'},'relationships':{'app':{'data':{'type':'apps','id':'6759832862'}}}}})['data'];sid=d['id'];statefile.write_text(json.dumps({'id':sid},indent=2))
existing=api('GET','/reviewSubmissions/'+sid+'/items?include=appAssetLibraryImage,appAssetLibraryVideo,appStoreVersion&limit=200')['data']
refs=[('appAssetLibraryImage','appAssetLibraryImages',x['id']) for x in images]+[('appAssetLibraryVideo','appAssetLibraryVideos',video['id'])]
def ids(items):
 out=set()
 for d in items:
  rel=d.get('relationships',{});assert not rel.get('appStoreVersion',{}).get('data'),'Never include measurement binary in standalone asset review'
  for key,typ,_ in refs:
   x=rel.get(key,{}).get('data')
   if x:out.add((typ,x['id']))
 return out
have=ids(existing)
for key,typ,rid in refs:
 if (typ,rid) not in have:
  api('POST','/reviewSubmissionItems',{'data':{'type':'reviewSubmissionItems','relationships':{'reviewSubmission':{'data':{'type':'reviewSubmissions','id':sid}},key:{'data':{'type':typ,'id':rid}}}}})
  print('Added',key,rid,flush=True)
items=api('GET','/reviewSubmissions/'+sid+'/items?include=appAssetLibraryImage,appAssetLibraryVideo,appStoreVersion&limit=200')['data'];assert len(items)==31;assert ids(items)=={(typ,rid) for _,typ,rid in refs}
d=api('PATCH','/reviewSubmissions/'+sid,{'data':{'type':'reviewSubmissions','id':sid,'attributes':{'submitted':True}}})
check=api('GET','/reviewSubmissions/'+sid);v=api('GET','/appStoreVersions/'+vid)['data'];assert v['attributes']['appStoreState']=='PREPARE_FOR_SUBMISSION' and v['attributes']['releaseType']=='MANUAL'
summary={'id':sid,'attributes':check['data']['attributes'],'asset_count':31,'images':30,'videos':1,'item_ids':[x['id'] for x in items],'asset_ids':[{'type':typ,'id':rid} for _,typ,rid in refs],'app_version_submitted':False,'measurement_binary_submitted':False,'draft_version_state':v['attributes']['appStoreState'],'releaseType':'MANUAL','public_placements_changed':False,'PPO_changed':False}
(p/'assets-review-submitted.json').write_text(json.dumps(summary,indent=2));print(summary['id'],summary['attributes'],flush=True)
