import json,requests,subprocess,pathlib
p=pathlib.Path('/Users/entaku/repository/copyPaste/build/international-rollout');q=json.loads((p/'cohort-US.request.json').read_text());q['keepEmptyRows']=True
q['dimensionFilter']={'andGroup':{'expressions':[q['dimensionFilter'],{'filter':{'fieldName':'cohortNthDay','inListFilter':{'values':['0001','0007']}}}]}}
t=subprocess.run(['gcloud','auth','application-default','print-access-token'],capture_output=True,text=True);assert t.returncode==0
r=requests.post('https://analyticsdata.googleapis.com/v1beta/properties/538234875:runReport',headers={'Authorization':'Bearer '+t.stdout.strip(),'x-goog-user-project':'voilog'},json=q,timeout=40)
(p/'cohort-US-D1D7.request.json').write_text(json.dumps(q));(p/'cohort-US-D1D7.response.json').write_text(r.text);print(r.status_code,r.text[:1800])
