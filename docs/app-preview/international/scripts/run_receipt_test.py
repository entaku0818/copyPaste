import plistlib,pathlib,subprocess,time,json
out=pathlib.Path('build/international-release');src=pathlib.Path('build/app-preview/Build/Products/ClipKit_ClipKit_iphonesimulator27.1-arm64.xctestrun');d=plistlib.load(src.open('rb'))
for c in d['TestConfigurations']:
 for t in c['TestTargets']:
  if t['BlueprintName']=='ClipKitUITests':t.setdefault('EnvironmentVariables',{})['CLIPKIT_RECEIPT_FIXTURE']='1'
run=src.with_name('ClipKit-Receipt.xctestrun');plistlib.dump(d,run.open('wb'))
udid='F1A7FF0A-6CBC-40C6-A0B9-72B5C210C590'
subprocess.run(['xcrun','simctl','uninstall',udid,'com.entaku.clipkit'],check=True)
log=out/'receipt-ui.log'
with log.open('w') as f:
 p=subprocess.Popen(['xcodebuild','test-without-building','-xctestrun',str(run),'-destination','platform=iOS Simulator,id='+udid,'-only-testing:ClipKitUITests/MeasurementUITests','-parallel-testing-enabled','NO','-resultBundlePath',str(out/'receipt-ui.xcresult')],stdout=f,stderr=subprocess.STDOUT)
 injected=False
 while p.poll() is None:
  if not injected and 'KEYBOARD_COUNTER_FIXTURE_READY' in log.read_text():
   r=subprocess.run(['xcrun','simctl','get_app_container',udid,'com.entaku.clipkit','group.com.entaku.clipkit'],capture_output=True,text=True);r.check_returncode()
   directory=r.stdout.strip();assert pathlib.Path(directory).is_dir()
   subprocess.run(['build/international-release/counter-harness/counter',directory,'record'],check=True)
   state=json.load(open(pathlib.Path(directory)/'keyboard-usage.json'));assert state['consent'] and state['count']==2,state
   (out/'receipt-fixture.json').write_text(json.dumps({'kind':'host-fixture, not a real keyboard tap','requests':2,'schema_keys':sorted(state),'explicit_ui_opt_in':True,'injected_after_marker':True},indent=2));injected=True;print('Injected two dummy requests after UI consent',flush=True)
  time.sleep(0.5)
 assert p.returncode==0,p.returncode
 assert injected
print('Consent/save/recall UI and foreground aggregate test passed',flush=True)
