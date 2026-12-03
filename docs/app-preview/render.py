"""Render actual Simulator footage. Usage: python3 docs/app-preview/render.py timeline.json.
Timeline: [{"start":seconds,"end":seconds,"duration":seconds,"caption":text}, ...]
"""
import json, subprocess, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
root = Path(__file__).resolve().parents[2]
out = root / 'build/app-preview-artifacts'
out.mkdir(parents=True, exist_ok=True)
scenes = json.loads(Path(sys.argv[1]).read_text())
font = ImageFont.truetype('/System/Library/Fonts/ヒラギノ角ゴシック W6.ttc', 42)
for i, scene in enumerate(scenes):
    caption = Image.new('RGBA', (886, 160), '#10101a')
    ImageDraw.Draw(caption).text((443, 80), scene['caption'], font=font, fill='#ffffff', anchor='mm')
    caption.save(out / f'caption-{i}.png')
    speed = scene['duration'] / (scene['end'] - scene['start'])
    subprocess.run(['ffmpeg','-y','-i',str(out/'raw.mov'),'-loop','1','-i',str(out/f'caption-{i}.png'),
        '-filter_complex',f'[0:v]fps=30,trim=start={scene["start"]}:end={scene["end"]},setpts={speed}*(PTS-STARTPTS),fps=30,scale=810:1760:force_original_aspect_ratio=decrease,pad=886:1920:(ow-iw)/2:160:color=0x10101a[v];[v][1:v]overlay=0:0,format=yuv420p[out]',
        '-map','[out]','-an','-t',str(scene['duration']),'-c:v','libx264','-profile:v','high','-level:v','4.0',
        '-b:v','11M','-minrate','11M','-maxrate','11M','-bufsize','22M','-x264-params','nal-hrd=cbr:force-cfr=1',
        '-threads','2',str(out/f'scene-{i}.mp4')],check=True,stdout=subprocess.DEVNULL,stderr=subprocess.PIPE)
(out/'concat.txt').write_text(''.join(f"file 'scene-{i}.mp4'\n" for i in range(len(scenes))))
subprocess.run(['ffmpeg','-y','-f','concat','-safe','0','-i',str(out/'concat.txt'),'-f','lavfi','-i','anullsrc=r=48000:cl=stereo',
    '-map','0:v','-map','1:a','-c:v','copy','-c:a','aac_at','-aac_at_mode','cbr','-b:a','256k','-shortest','-movflags','+faststart',str(out/'ClipKit-AppPreview-ja.mp4')],check=True)
subprocess.run(['ffmpeg','-y','-ss','19','-i',str(out/'ClipKit-AppPreview-ja.mp4'),'-frames:v','1',str(out/'poster.png')],check=True)
