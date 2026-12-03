import pathlib,subprocess,json,tempfile,os
from dotenv import dotenv_values
root=pathlib.Path.cwd();ipa=root/'build/international-release/export/ClipKit.ipa';assert ipa.is_file()
vals=dotenv_values(root/'.env');key={'key_id':vals['APP_STORE_CONNECT_API_KEY_KEY_ID'],'issuer_id':vals['APP_STORE_CONNECT_API_KEY_ISSUER_ID'],'key':vals['APP_STORE_CONNECT_API_KEY_CONTENT'].replace('\\n','\n'),'in_house':False}
# Temporary credential file is mode 0600 and deleted after fastlane. No values printed.
with tempfile.NamedTemporaryFile(mode='w',suffix='.json',prefix='clipkit-asc-',delete=True) as f:
 os.chmod(f.name,0o600);json.dump(key,f);f.flush()
 result=subprocess.run(['bundle','exec','fastlane','run','upload_to_testflight','ipa:'+str(ipa),'api_key_path:'+f.name,'skip_waiting_for_build_processing:true','skip_submission:true','distribute_external:false'],stdout=open(root/'build/international-release/upload-binary.log','w'),stderr=subprocess.STDOUT)
 assert result.returncode==0,result.returncode
print('Fastlane prebuilt binary upload completed; no app review submission or release by this command')
