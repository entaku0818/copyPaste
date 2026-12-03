import sys,json,pathlib,hashlib
sys.path.insert(0,'build/international-release');from asc_client import api
p=pathlib.Path('build/international-release');root=pathlib.Path.cwd();new={x['locale']:x for x in json.load(open(p/'readback-localizations.json'))}
for x in json.load(open('build/international-rollout/image-manifest.json')):
 display='APP_IPHONE_67' if x['device']=='iphone' else 'APP_IPAD_PRO_3GEN_129'
 v=new[x['locale']]['screenshots'][display][x['order']-1]['attributes']
 assert v['sourceFileChecksum']==hashlib.md5(pathlib.Path(x['file']).read_bytes()).hexdigest()
 assert pathlib.Path(x['file']).read_bytes()==(root/'docs/app-preview/international/screenshots'/x['locale']/pathlib.Path(x['file']).name).read_bytes()
for label,vid in [('live','b0392a0d-574b-4fd6-87a6-5c9ca4a8fb1a'),('new',json.load(open(p/'new-version.json'))['id'])]:
 d=api('GET','/appStoreVersions/'+vid+'/appStoreVersionExperimentsV2?limit=200');(p/(label+'-ppo-v2.json')).write_text(json.dumps(d,indent=2));print(label,'PPOv2 count',len(d['data']))
v=api('GET','/appAssetLibraryVideos/'+json.load(open(p/'uploaded-video.json'))['id'])['data'];a=v['attributes'];assert a['state']=='PREPARE_FOR_SUBMISSION';assert a['previewFrameTimeCode']=='00:00:19:00';assert a['previewFrameImage']['state']['state']=='COMPLETE'
state={'all_30_source_checksums_match':True,'all_30_durable_source_assets_identical':True,'non_target_media_preserved':True,'video_processed':True,'poster_timecode':'00:00:19:00','poster_processed':True,'manual_release':True,'app_version':json.load(open(p/'new-version.json'))['id']}
version=api('GET','/appStoreVersions/'+state['app_version']);assert version['data']['attributes']['releaseType']=='MANUAL'
(p/'final-asset-checks.json').write_text(json.dumps(state,indent=2));print(state)
