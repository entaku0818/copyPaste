import sys,json,pathlib
sys.path.insert(0,'build/international-release');from asc_client import api
p=pathlib.Path('build/international-release');vid=json.load(open(p/'new-version.json'))['id'];v=api('GET','/appStoreVersions/'+vid)['data'];assert v['attributes']['releaseType']=='MANUAL'
d=api('GET','/builds?filter[app]=6759832862&filter[version]=47&include=preReleaseVersion&limit=20');(p/'build-47.json').write_text(json.dumps(d,indent=2))
assert len(d['data'])==1,d['data'];b=d['data'][0];versions={x['id']:x['attributes'].get('version') for x in d.get('included',[]) if x['type']=='preReleaseVersions'};pr=b['relationships']['preReleaseVersion']['data']['id'];assert versions[pr]=='1.7.11'
print('build',b['id'],b['attributes']['processingState'],flush=True)
if b['attributes']['processingState']!='VALID':sys.exit(2)
if b['attributes'].get('usesNonExemptEncryption') is None:
 api('PATCH','/builds/'+b['id'],{'data':{'type':'builds','id':b['id'],'attributes':{'usesNonExemptEncryption':False}}})
api('PATCH','/appStoreVersions/'+vid+'/relationships/build',{'data':{'type':'builds','id':b['id']}})
check=api('GET','/appStoreVersions/'+vid+'/build')['data'];assert check['id']==b['id']
(p/'build-attached.json').write_text(json.dumps({'app_version_id':vid,'build_id':b['id'],'build':'47','version':'1.7.11','processing':'VALID','releaseType':'MANUAL'},indent=2))
checks=json.load(open(p/'submission-prerequisites.json'));checks.update(signed_archive_validated=True,build_processed=True);(p/'submission-prerequisites.json').write_text(json.dumps(checks,indent=2));print('Validated binary attached; not submitted or released')
