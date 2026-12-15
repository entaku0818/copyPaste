"""Reproduce quality-v2 without modifying v1 or original capture; Pillow + ffmpeg."""
import hashlib,json,subprocess
from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
R=Path(__file__).resolve().parents[3]; D=Path(__file__).resolve().parent
O=R/'build/social-promo/2026-12-15/quality-v2';O.mkdir(parents=True,exist_ok=True)
S=R/'build/app-preview-artifacts/raw.mov'
F='/System/Library/Fonts/ヒラギノ角ゴシック W6.ttc'
def font(n):return ImageFont.truetype(F,n)
def run(a):subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-filter_complex_threads','2']+a,check=True)
# Each crop is one continuous rectangle from the real recording, never recomposed UI.
scenes=[(87.3,2,'いつもの返信を、','手元に。','よく使う文章を定型文に',44,220,1120,1100),
(80,2,'返信を、登録。','','01  定型文を追加',0,170,1206,1200),
(83.3,1.5,'名前をつけて。','','02  タイトルを入力',44,220,1120,1100),
(85.6,2.5,'本文を入力。','','03  いつものお礼を保存',44,220,1120,1100),
(88.7,2,'保存で、準備完了。','','04  右上の「保存」',0,170,1206,1200),
(90.3,3,'一覧から、選ぶ。','','05  登録した文章を管理',0,220,1206,1200),
(94.5,3,'文章を、すぐ確認。','','06  お礼の返信を開く',44,220,1120,1100)]
for i,(start,dur,t1,t2,sub,x,y,w,h) in enumerate(scenes):
    im=Image.new('RGB',(1080,1920),'#101321');d=ImageDraw.Draw(im)
    d.text((76,112),'ClipKit',font=font(40),fill='#a6b5ff')
    d.text((76,218),t1,font=font(76),fill='white')
    if t2:d.text((76,315),t2,font=font(76),fill='white')
    else:d.text((76,330),sub,font=font(37),fill='#b9c5e9')
    d.rounded_rectangle((0,490,1080,1580),radius=35,fill='#1b1b1e')
    d.text((76,1655),sub if t2 else 'よく使う文章を、まとめて管理。',font=font(36),fill='#e3e7f5')
    d.text((76,1740),'定型文は無料で3件まで',font=font(32),fill='#b9c5e9')
    d.rounded_rectangle((76,1840,1004,1848),radius=4,fill='#30384c')
    d.rounded_rectangle((76,1840,76+int(928*(i+1)/7),1848),radius=4,fill='#8e9fff')
    im.save(O/f'layout-{i}.png')
    n=round(dur*30)
    filt=f"[0:v]trim=duration={dur},setpts=PTS-STARTPTS,fps=30,crop={w}:{h}:{x}:{y},scale=1080:1090,zoompan=z='1+0.025*on/{n}':x='iw/2-iw/zoom/2':y='0':d=1:s=1080x1090:fps=30[v];[1:v][v]overlay=0:490,format=yuv420p[out]"
    run(['-ss',str(start),'-i',str(S),'-loop','1','-i',str(O/f'layout-{i}.png'),'-filter_complex',filt,'-map','[out]','-t',str(dur),'-an','-r','30','-c:v','libx264','-crf','18','-threads','2',str(O/f'scene-{i}.mp4')])
# Editorial end card, not a simulated store/search interface.
im=Image.new('RGB',(1080,1920),'#101321');d=ImageDraw.Draw(im)
icon=Image.open(R/'ios/copyPaste/Assets.xcassets/AppIcon.appiconset/Frame 170.png').convert('RGB').resize((300,300),Image.Resampling.LANCZOS)
mask=Image.new('L',(300,300));ImageDraw.Draw(mask).rounded_rectangle((0,0,300,300),radius=65,fill=255)
im.paste(icon,(390,380),mask)
d.text((540,810),'ClipKit',font=font(112),fill='white',anchor='mm')
d.text((540,965),'いつもの返信を、手元に。',font=font(53),fill='#c8d2f4',anchor='mm')
d.rounded_rectangle((90,1130,990,1360),radius=42,fill='#788cff')
d.text((540,1200),'App Storeで',font=font(47),fill='#101321',anchor='mm')
d.text((540,1290),'「ClipKit」を検索',font=font(66),fill='#101321',anchor='mm')
d.text((540,1510),'コピー履歴・クリップボード',font=font(39),fill='#b9c5e9',anchor='mm')
d.text((540,1660),'定型文は無料で3件まで',font=font(34),fill='#b9c5e9',anchor='mm')
im.save(O/'cta.png')
run(['-loop','1','-i',str(O/'cta.png'),'-t','5','-vf','fps=30,format=yuv420p','-an','-r','30','-c:v','libx264','-crf','18','-threads','2',str(O/'scene-7.mp4')])
(O/'concat.txt').write_text(''.join(f"file 'scene-{i}.mp4'\n" for i in range(8)))
V=O/'ClipKit-Social-ja-quality-v2.mp4'
run(['-f','concat','-safe','0','-i',str(O/'concat.txt'),'-f','lavfi','-i','anullsrc=r=48000:cl=stereo','-map','0:v','-map','1:a','-c:v','copy','-c:a','aac','-b:a','128k','-shortest','-movflags','+faststart',str(V)])
run(['-ss','18','-i',str(V),'-frames:v','1',str(O/'poster.png')])
run(['-i',str(V),'-vf','fps=1,scale=375:667','-frames:v','21',str(O/'phone-%02d.png')])
# Readable review sheets: 7 frames each at exactly 375px equivalent width.
for page in range(3):
    sheet=Image.new('RGB',(375*7,697),'#ffffff')
    sd=ImageDraw.Draw(sheet)
    for col in range(7):
        sec=page*7+col
        sheet.paste(Image.open(O/f'phone-{sec+1:02d}.png'),(col*375,30))
        sd.text((col*375+8,4),f'{sec}s',fill='black')
    sheet.save(O/f'phone-sheet-{page+1}.jpg')
bounds=[60,120,165,240,300,390,480]
for f in [v+j for v in bounds for j in (-1,0,1)]:
    run(['-i',str(V),'-vf',f'select=eq(n\\,{f}),scale=375:667','-frames:v','1',str(O/f'boundary-{f}.png')])
probe=json.loads(subprocess.check_output(['ffprobe','-v','error','-show_streams','-show_format','-of','json',str(V)]))
(D/'quality-v2-ffprobe.json').write_text(json.dumps(probe,indent=2)+'\n')
run(['-i',str(V),'-f','null','-'])
black=subprocess.run(['ffmpeg','-hide_banner','-i',str(V),'-vf','blackdetect=d=0.015:pix_th=0.02:pic_th=0.98','-an','-f','null','-'],capture_output=True,text=True,check=True)
(O/'blackdetect.log').write_text(black.stderr)
hashfile=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
(D/'quality-v2-validation.json').write_text(json.dumps({'video_sha256':hashfile(V),'poster_sha256':hashfile(O/'poster.png'),'source_sha256':hashfile(S),'v1_sha256':hashfile(R/'build/social-promo/2026-12-15/ClipKit-Social-ja.mp4'),'scene_specs':scenes,'cut_frames':bounds,'boundary_frames':[v+j for v in bounds for j in (-1,0,1)],'decode':'all frames success','black_segments':[l for l in black.stderr.splitlines() if 'black_start:' in l]},ensure_ascii=False,indent=2)+'\n')

run(['-ss','11','-i',str(R/'build/social-promo/2026-12-15/ClipKit-Social-ja.mp4'),'-frames:v','1','-vf','scale=375:667',str(O/'before-375.png')])
from PIL import Image,ImageDraw
from pathlib import Path
p=O
for page,bs in enumerate([[60,120,165,240],[300,390,480]]):
 im=Image.new('RGB',(1125,697*len(bs)),'white');d=ImageDraw.Draw(im)
 for row,b in enumerate(bs):
  for col,f in enumerate([b-1,b,b+1]):
   im.paste(Image.open(p/f'boundary-{f}.png'),(375*col,697*row+30));d.text((375*col+5,697*row+5),str(f),fill='black')
 im.save(p/f'boundaries-{page+1}.jpg')
im=Image.new('RGB',(750,697),'white');im.paste(Image.open(p/'before-375.png'),(0,30));im.paste(Image.open(p/'phone-08.png'),(375,30));ImageDraw.Draw(im).text((10,5),'v1 / quality-v2 (375px each)',fill='black');im.save(p/'before-after-375.jpg')
