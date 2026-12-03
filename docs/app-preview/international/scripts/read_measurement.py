import requests,subprocess,json,pathlib,sys
out=pathlib.Path('/Users/entaku/repository/copyPaste/build/international-rollout');t=subprocess.run(['gcloud','auth','application-default','print-access-token'],capture_output=True,text=True);assert t.returncode==0
h={'Authorization':'Bearer '+t.stdout.strip(),'x-goog-user-project':'voilog'};url='https://analyticsdata.googleapis.com/v1beta/properties/538234875:runReport'
queries={
'cohort-US':{'dimensions':[{'name':'cohort'},{'name':'cohortNthDay'}],'metrics':[{'name':'cohortActiveUsers'},{'name':'cohortTotalUsers'}],'cohortSpec':{'cohorts':[{'name':'nov01-23','dimension':'firstSessionDate','dateRange':{'startDate':'2026-11-01','endDate':'2026-11-23'}}],'cohortsRange':{'granularity':'DAILY','startOffset':0,'endOffset':7}},'dimensionFilter':{'filter':{'fieldName':'countryId','stringFilter':{'matchType':'EXACT','value':'US'}}}},
'first-session-operation-US':{'dateRanges':[{'startDate':'2026-11-01','endDate':'2026-11-30'}],'dimensions':[{'name':'firstSessionDate'},{'name':'eventName'}],'metrics':[{'name':'totalUsers'},{'name':'eventCount'}],'dimensionFilter':{'andGroup':{'expressions':[{'filter':{'fieldName':'countryId','stringFilter':{'value':'US','matchType':'EXACT'}}},{'filter':{'fieldName':'eventName','inListFilter':{'values':['copy_item','add_snippet','first_open']}}}]}}}}
for label,q in queries.items():
 r=requests.post(url,headers=h,json=q,timeout=40);(out/(label+'.request.json')).write_text(json.dumps(q));(out/(label+'.response.json')).write_text(r.text);print(label,r.status_code,r.text[:1000],flush=True)
sys.path.insert(0,'/Users/entaku/repository/memo/scripts');from get_appstore_analytics import get_headers,BASE_URL
h=get_headers()
for label,path in [('asc-versions','/apps/6759832862/appStoreVersions?limit=200'),('asc-ppo','/appStoreVersions/b0392a0d-574b-4fd6-87a6-5c9ca4a8fb1a/appStoreVersionExperiments?limit=200')]:
 r=requests.get(BASE_URL+path,headers=h,timeout=40);(out/(label+'.json')).write_text(r.text);print(label,r.status_code,flush=True)
