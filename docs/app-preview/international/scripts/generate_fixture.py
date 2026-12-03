from pathlib import Path
import re,json
root=Path(__file__).resolve().parents[3]
out=root/'build/international-rollout'
# Asset-only translations: UI labels prefer the shipping Localizable.strings.
triples={
'Team sync moved to 10am tomorrow. Slides are in the shared folder':['Teammeeting morgen um 10 Uhr. Die Folien liegen im gemeinsamen Ordner.','팀 회의는 내일 오전 10시입니다. 자료는 공유 폴더에 있습니다.','團隊會議改到明天上午10點，資料已放在共用資料夾。'],
'Team sync moved to 10am tomorrow':['Teammeeting morgen um 10 Uhr','팀 회의는 내일 오전 10시입니다','團隊會議改到明天上午10點'],
'Just now':['Gerade eben','방금 전','剛剛'], '3 min ago':['Vor 3 Min.','3분 전','3分鐘前'],'12 min ago':['Vor 12 Min.','12분 전','12分鐘前'],'25 min ago':['Vor 25 Min.','25분 전','25分鐘前'],'40 min ago':['Vor 40 Min.','40분 전','40分鐘前'],
'1 hr ago':['Vor 1 Std.','1시간 전','1小時前'],'2 hr ago':['Vor 2 Std.','2시간 전','2小時前'],'5 hr ago':['Vor 5 Std.','5시간 전','5小時前'],
'Thanks again for your time yesterday. Let me know if you have any questions.':['Vielen Dank für Ihre Zeit gestern. Bei Fragen melden Sie sich gern.','어제 시간 내주셔서 감사합니다. 궁금한 점이 있으면 알려 주세요.','感謝您昨天抽空。如有任何問題，歡迎與我聯絡。'],
'1 day ago':['Vor 1 Tag','1일 전','1天前'],'2 days ago':['Vor 2 Tagen','2일 전','2天前'],'3 days ago':['Vor 3 Tagen','3일 전','3天前'],'4 days ago':['Vor 4 Tagen','4일 전','4天前'],'5 days ago':['Vor 5 Tagen','5일 전','5天前'],'6 days ago':['Vor 6 Tagen','6일 전','6天前'],'7 days ago':['Vor 7 Tagen','7일 전','7天前'],
'Hi, this is Alex from ClipKit. Thanks for reaching out!':['Hallo, hier ist Alex von ClipKit. Vielen Dank für Ihre Nachricht!','안녕하세요, ClipKit의 Alex입니다. 연락 주셔서 감사합니다!','您好，我是ClipKit的Alex。感謝您的聯絡！'],
'Wire to: ClipKit Bank, Acct 1234567, Routing 021000021':['Bankverbindung: ClipKit Bank, Konto 1234567 (Beispiel)','입금 계좌: ClipKit 은행 1234567 (예시)','匯款帳號：ClipKit銀行 1234567（範例）'],
'Wi-Fi: ClipKit-Office (ask IT for the password)':['WLAN: ClipKit-Office (Passwort bei der IT)','Wi-Fi: ClipKit-Office (비밀번호는 담당자에게 문의)','Wi-Fi：ClipKit-Office（密碼請洽資訊人員）'],
'Today 2:32 PM':['Heute 14:32','오늘 오후 2:32','今天下午2:32'],
'Hey! About tomorrow':['Hallo! Wegen morgen …','안녕! 내일 말인데','嗨！關於明天的事'],
'Yep, 10am right?':['Ja, um 10 Uhr, oder?','응, 오전 10시 맞지?','對，上午10點吧？'],
'Yes! Could you resend the slides link from earlier?':['Genau! Kannst du den Link zu den Folien noch einmal senden?','맞아! 아까 보낸 자료 링크를 다시 보내 줄래?','沒錯！可以再傳一次剛才的資料連結嗎？'],
'Thanks! And where are we meeting?':['Danke! Wo treffen wir uns?','고마워! 어디서 만나지?','謝謝！我們在哪裡見面？'],
'One sec, sending it now':['Moment, ich sende ihn dir.','잠깐만, 지금 보낼게.','等一下，馬上傳給你。'],
'6 items':['6 Einträge','6개 항목','6個項目'],
'Greeting':['Begrüßung','인사','問候'],
'Hi there, thanks for reaching out! I\'ll get back to you shortly.':['Vielen Dank für Ihre Nachricht! Ich melde mich in Kürze.','연락 주셔서 감사합니다! 곧 답변드리겠습니다.','感謝您的聯絡！我會盡快回覆。'],
'Scheduling':['Terminabstimmung','일정 조율','安排時間'],
'Would any of these times work for you?\n• Tue, Oct 14, 2:00–3:00 PM':['Passt Ihnen einer dieser Termine?\n• Dienstag, 14. Oktober, 14–15 Uhr','다음 시간 중 언제가 괜찮으신가요?\n• 10월 14일 화요일 오후 2~3시','以下時間您方便嗎？\n・10月14日（週二）下午2至3點'],
'Thank you':['Vielen Dank','감사 인사','致謝'],
'Thank you so much for taking the time to meet today.':['Vielen Dank, dass Sie sich heute Zeit genommen haben.','오늘 바쁘신 중에 시간 내주셔서 감사합니다.','感謝您今天撥空見面。'],
'Signature':['Signatur','서명','簽名'],
'Daily report':['Tagesbericht','일일 보고','工作日報'],
'Daily report {date}\nToday I worked on:':['Tagesbericht {Datum}\nHeute erledigt:','일일 보고 {날짜}\n오늘 한 일:','工作日報 {日期}\n今日工作：'],
'Running late':['Verspätung','지각 안내','遲到通知'],
'Running about 10 minutes late, sorry about that!':['Ich komme etwa 10 Minuten später. Entschuldigung!','10분 정도 늦을 것 같아요. 죄송합니다!','我會晚到大約10分鐘，不好意思！'],
'Shipping':['Versand','배송지','配送地址'],'Meeting link':['Meeting-Link','회의 링크','會議連結'],
'Always On':['Dauerbetrieb','상시 실행','常駐執行'],'History':['Verlauf','기록','歷史紀錄'],'Favorites':['Favoriten','즐겨찾기','收藏'],'Snippets':['Textbausteine','상용구','常用文字'],'Settings':['Einstellungen','설정','設定'],'Search history...':['Verlauf durchsuchen …','기록 검색…','搜尋歷史紀錄…'],'All':['Alle','전체','全部'],'Email':['E-Mail','이메일','電子郵件'],'Phone':['Telefon','전화','電話'],'Code':['Code','코드','程式碼'],'Address':['Adresse','주소','地址'],'Text':['Text','텍스트','文字'],'Image':['Bild','이미지','圖片'],'Edit':['Bearbeiten','편집','編輯']
}
captions={
'de-DE':['Kopierten Text\nim Verlauf finden','Aus dem Verlauf\ndirekt einfügen','Antworten speichern.\nNicht neu tippen.','Wichtige Texte\ngriffbereit halten','Clips auf dem\nHome-Bildschirm'],
'ko':['복사한 글을\n기록에서 찾으세요','앱을 바꾸지 않고\n기록에서 붙여넣기','자주 쓰는 답장,\n다시 입력하지 마세요','중요한 복사 내용은\n즐겨찾기에 보관','홈 화면에서 만나는\n클립보드'],
'zh-Hant':['複製過的文字，\n從歷史紀錄找回','不用切換App，\n直接從紀錄貼上','常用回覆，\n不必重複輸入','重要的複製內容，\n加入收藏','在主畫面，\n查看剪貼簿']}
footnotes={'de-DE':'Pro-Beispiel · Kostenlos: 3 Textbausteine','ko':'Pro 사용 예시 · 무료: 상용구 3개','zh-Hant':'Pro功能示範 · 免費版可儲存3則常用文字'}
source=(root/'ios/copyPaste/DebugMode/StoreScreenshotViews.swift').read_text()
alltypes=set(re.findall(r'\b(?:struct|enum)\s+(\w+)',source))
for idx,(locale,prefix) in enumerate([('de-DE','DE'),('ko','KO'),('zh-Hant','TW')]):
 trans={k:v[idx] for k,v in triples.items()}
 # Use actual shipping labels when an English localized key maps to them.
 def strings(loc):
  t=(root/f'ios/copyPaste/{loc}.lproj/Localizable.strings').read_text()
  return {json.loads('"'+a+'"'):json.loads('"'+b+'"') for a,b in re.findall(r'"((?:[^"\\]|\\.)*)"\s*=\s*"((?:[^"\\]|\\.)*)"',t)}
 en=strings('en-US');target=strings(locale)
 for k,v in en.items():
  if v in trans and k in target:trans[v]=target[k]
 s=source.replace('import SwiftUI','import SwiftUI\nimport XCTest\n@testable import ClipKit')
 for name in sorted(alltypes,key=len,reverse=True):s=re.sub(r'\b'+name+r'\b',prefix+name,s)
 def replace(m):
  try:v=json.loads(m[0])
  except:return m[0]
  return json.dumps(trans.get(v,v),ensure_ascii=False)
 s=re.sub(r'"(?:[^"\\]|\\.)*"',replace,s)
 # Asset fixtures are isolated test-only copies; shipping app source is untouched.
 tests='''
@MainActor final class PREFIXInternationalScreenshots: XCTestCase {
 func testRender() throws {
  let screens: [ScreenshotScreen] = [.clipboardHistory,.keyboardPreview,.snippets,.favorites,.widget]
  let captions: [String] = CAPTIONS
  let dir = URL(fileURLWithPath: "/tmp/clipkit-international-LOCALE")
  try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
  for (i,screen) in screens.enumerated() {
   for (device,w,h,scale) in [("iphone",440.0,956.0,3.0),("ipad",1024.0,1366.0,2.0)] {
    let view = AppStoreScreenshotView(caption: captions[i], background: screen.screenshotBackground) {
     RealScaleScreen {
      Group {
       switch i {
       case 0: PREFIXStoreShotHistoryView(language: .english)
       case 1: PREFIXStoreShotKeyboardView(language: .english)
       case 2: PREFIXStoreShotSnippetsView(language: .english)
       case 3: PREFIXStoreShotFavoritesView(language: .english)
       default: PREFIXStoreShotWidgetView(language: .english)
       }
      }
     }
    }.overlay(alignment: .top) {
     if i == 1 || i == 2 || i == 4 {
      Text(i == 4 ? WIDGETNOTE : (i == 1 ? KEYBOARDNOTE : FOOTNOTE)).font(.system(size: device == "iphone" ? 12 : 17,weight: .medium))
       .foregroundStyle(.white).padding(.top, h * 0.139)
     }
    }.frame(width:w,height:h)
    let renderer = ImageRenderer(content:view)
    renderer.proposedSize = ProposedViewSize(width:w,height:h); renderer.scale=scale
    let data = try XCTUnwrap(renderer.uiImage?.pngData())
    try data.write(to: dir.appendingPathComponent(String(format:"%02d",i+1)+"_"+device+"_"+screen.rawValue+".png"))
   }
  }
 }
}
'''.replace('CAPTIONS',json.dumps(captions[locale],ensure_ascii=False)).replace('KEYBOARDNOTE',json.dumps({'de-DE':'Pro-Beispiel · Tastatur zuvor aktivieren','ko':'Pro 사용 예시 · 키보드 설정 필요','zh-Hant':'Pro功能示範 · 需先啟用鍵盤'}[locale],ensure_ascii=False)).replace('WIDGETNOTE',json.dumps({'de-DE':'Widget nur mit ClipKit Pro','ko':'위젯은 ClipKit Pro에서 이용 가능','zh-Hant':'小工具需使用ClipKit Pro'}[locale],ensure_ascii=False)).replace('FOOTNOTE',json.dumps(footnotes[locale],ensure_ascii=False)).replace('LOCALE',locale).replace('PREFIX',prefix)
 # Outer shared RealScaleScreen is from app, inner fixture types were prefixed above.
 s+='\n'+tests
 f=out/'sources'/f'{prefix}InternationalScreenshots.swift';f.write_text(s)
 (root/'ios/copyPasteTests'/f'{prefix}InternationalScreenshots.swift').write_text(s)
(out/'translations.json').write_text(json.dumps({'captions':captions,'sample_strings':triples,'footnotes':footnotes},ensure_ascii=False,indent=2))
print('Generated isolated screenshot fixtures; product source unchanged.')
