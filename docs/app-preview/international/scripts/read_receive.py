import requests,json,pathlib,subprocess
out=pathlib.Path('build/international-release')
t=subprocess.run(['gcloud','auth','application-default','print-access-token'],capture_output=True,text=True);assert t.returncode==0
q={'dimensions':[{'name':'eventName'}],'metrics':[{'name':'eventCount'}],'dimensionFilter':{'filter':{'fieldName':'eventName','inListFilter':{'values':['snippet_save_completed','keyboard_snippet_insert_requested']}}},'returnPropertyQuota':False}
r=requests.post('https://analyticsdata.googleapis.com/v1beta/properties/538234875:runRealtimeReport',headers={'Authorization':'Bearer '+t.stdout.strip(),'x-goog-user-project':'voilog'},json=q,timeout=40)
(out/'receive-realtime.request.json').write_text(json.dumps(q));(out/'receive-realtime.response.json').write_text(r.text);print(r.status_code,r.text[:700])
