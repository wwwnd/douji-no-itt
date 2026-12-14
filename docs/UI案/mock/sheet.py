from PIL import Image, ImageDraw, ImageFont
import os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'img'))
F=ImageFont.truetype('../mock/fonts/ShipporiMincho-Bold.ttf',40)
names={1:'案1 挿絵と本文の欄',2:'案2 タロットの扇',3:'案3 糸でつなぐ見開き'}
rows=[('battle','戦い'),('menu','メニュー'),('lobby','ロビー')]
w,h=844,390; pad=70
S=Image.new('RGB',(pad+3*(w+16),pad+3*(h+16)),'#e4d8bc'); d=ImageDraw.Draw(S)
for c in range(3): d.text((pad+c*(w+16)+8,14),names[c+1],font=F,fill='#2a2536')
for r,(s,lab) in enumerate(rows):
    y=pad+r*(h+16)
    t=Image.new('RGBA',(h,60),(0,0,0,0)); ImageDraw.Draw(t).text((h//2-len(lab)*20,8),lab,font=F,fill='#2a2536'); t=t.rotate(90,expand=1); S.paste(t,(6,y),t)
    for c in range(3): S.paste(Image.open(f'案{c+1}_{s}.png').resize((w,h),Image.LANCZOS),(pad+c*(w+16),y))
S.save('比較_3案.png')
ims=[Image.open(f'共通_{s}.png').resize((w,h),Image.LANCZOS) for s in ['map','reward','settings','howto']]
S2=Image.new('RGB',(2*w+16,2*h+16),'#e4d8bc')
for i,im in enumerate(ims): S2.paste(im,((i%2)*(w+16),(i//2)*(h+16)))
S2.save('比較_共通の画面.png')
