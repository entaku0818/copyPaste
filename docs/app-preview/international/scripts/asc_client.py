import os,time,json,pathlib,requests,jwt
from dotenv import dotenv_values
BASE='https://api.appstoreconnect.apple.com/v1'

def headers():
 env=dotenv_values(pathlib.Path(__file__).resolve().parents[2]/'.env')
 key=env['APP_STORE_CONNECT_API_KEY_CONTENT'].replace('\\n','\n')
 token=jwt.encode({'iss':env['APP_STORE_CONNECT_API_KEY_ISSUER_ID'],'iat':int(time.time())-10,'exp':int(time.time())+1100,'aud':'appstoreconnect-v1'},key,algorithm='ES256',headers={'kid':env['APP_STORE_CONNECT_API_KEY_KEY_ID']})
 return {'Authorization':'Bearer '+token,'Content-Type':'application/json'}
def api(method,path,payload=None):
 r=requests.request(method,BASE+path,headers=headers(),json=payload,timeout=50)
 if not r.ok: raise RuntimeError(str(r.status_code)+' '+r.text[:1200])
 return r.json() if r.content else {}
