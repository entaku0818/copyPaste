"""Review submission only. Never releases an app. Requires verified privacy/UI prerequisites."""
import sys,json,pathlib
sys.path.insert(0,str(pathlib.Path(__file__).parent));from asc_client import api
p=pathlib.Path(__file__).parent
checks=json.load(open(p/'submission-prerequisites.json'))
assert all(checks[k] for k in ['tests_passed','signed_archive_validated','build_processed','privacy_declaration_aligned','policy_aligned','assets_processed','manual_release_verified'])
vid=json.load(open(p/'new-version.json'))['id'];v=api('GET','/appStoreVersions/'+vid)['data'];assert v['attributes']['releaseType']=='MANUAL';assert v['attributes']['versionString']=='1.7.11'
# Reuse only a draft owned by this exact version; do not modify unrelated submissions.
existing=api('GET','/apps/6759832862/reviewSubmissions?limit=200')['data']
drafts=[]
for s in existing:
 if s['attributes']['state']=='READY_FOR_REVIEW':
  items=api('GET','/reviewSubmissions/'+s['id']+'/items?include=appStoreVersion')['data']
  if any(x.get('relationships',{}).get('appStoreVersion',{}).get('data',{}).get('id')==vid for x in items):drafts.append(s)
assert len(drafts)<=1
if drafts:s=drafts[0]
else:
 s=api('POST','/reviewSubmissions',{'data':{'type':'reviewSubmissions','attributes':{'platform':'IOS'},'relationships':{'app':{'data':{'type':'apps','id':'6759832862'}}}}})['data']
 api('POST','/reviewSubmissionItems',{'data':{'type':'reviewSubmissionItems','relationships':{'reviewSubmission':{'data':{'type':'reviewSubmissions','id':s['id']}},'appStoreVersion':{'data':{'type':'appStoreVersions','id':vid}}}}})
d=api('PATCH','/reviewSubmissions/'+s['id'],{'data':{'type':'reviewSubmissions','id':s['id'],'attributes':{'submitted':True}}})
(p/'submitted-review.json').write_text(json.dumps(d,indent=2));print(d['data']['id'],d['data']['attributes'])
# Intentionally no appStoreVersionReleaseRequests and no automatic-release API.
