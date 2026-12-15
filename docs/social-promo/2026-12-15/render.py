"""Run from any directory: python3 docs/social-promo/2026-12-15/render.py."""
import json, subprocess, hashlib
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
root = Path(__file__).resolve().parents[3]
out = root/'build/social-promo/2026-12-15'
out.mkdir(parents=True, exist_ok=True)
source = root/'build/app-preview-artifacts/raw.mov'
scenes = [(70,74,4,'その返信、毎回入力してる？','よく使う文章は、定型文に。'),(81,90,9,'いつものお礼を登録','タイトルと本文を入力 → 保存'),(90,94,4,'定型文をまとめて管理','必要な文章を一覧から選択'),(94,99,5,'ClipKit','App Storeで「ClipKit」を検索')]
fontpath='/System/Library/Fonts/ヒラギノ角ゴシック W6.ttc'
def run(args):
    subprocess.run(['ffmpeg','-hide_banner','-loglevel','error','-y','-filter_complex_threads','2']+args,check=True)
for i,(start,end,duration,title,sub) in enumerate(scenes):
    im=Image.new('RGBA',(1080,1920),(0,0,0,0)); d=ImageDraw.Draw(im)
    d.rounded_rectangle((72,1060,1008,1260),radius=28,fill=(15,17,29,245),outline=(105,100,240,255),width=3)
    d.text((540,1120),title,font=ImageFont.truetype(fontpath,46),fill='white',anchor='mm')
    d.text((540,1200),sub,font=ImageFont.truetype(fontpath,32),fill='#d7d5ff',anchor='mm')
    im.save(out/f'caption-{i}.png')
    run(['-ss',str(start),'-i',str(source),'-loop','1','-i',str(out/f'caption-{i}.png'),'-filter_complex',f'[0:v]trim=duration={duration},setpts=PTS-STARTPTS,fps=30,scale=884:1920,pad=1080:1920:98:0:color=0x14151d,setsar=1[v];[v][1:v]overlay=0:0,format=yuv420p[out]','-map','[out]','-an','-t',str(duration),'-c:v','libx264','-crf','19','-threads','2',str(out/f'scene-{i}.mp4')])
(out/'concat.txt').write_text(''.join(f"file 'scene-{i}.mp4'\n" for i in range(4)))
video=out/'ClipKit-Social-ja.mp4'
run(['-f','concat','-safe','0','-i',str(out/'concat.txt'),'-f','lavfi','-i','anullsrc=r=48000:cl=stereo','-map','0:v','-map','1:a','-c:v','copy','-c:a','aac','-b:a','128k','-shortest','-movflags','+faststart',str(video)])
run(['-ss','19','-i',str(video),'-frames:v','1',str(out/'poster.png')])
run(['-i',str(video),'-vf','fps=1,scale=216:384,tile=6x4','-frames:v','1',str(out/'contact-sheet.jpg')])
probe=subprocess.check_output(['ffprobe','-v','error','-show_streams','-show_format','-of','json',str(video)])
(root/'docs/social-promo/2026-12-15/ffprobe.json').write_bytes(probe)
run(['-i',str(video),'-f','null','-'])
(root/'docs/social-promo/2026-12-15/validation.json').write_text(json.dumps({'sha256':hashlib.sha256(video.read_bytes()).hexdigest(),'source_sha256':hashlib.sha256(source.read_bytes()).hexdigest(),'decode':'all frames decoded without errors','bytes':video.stat().st_size,'scenes':scenes},ensure_ascii=False,indent=2)+'\n')
