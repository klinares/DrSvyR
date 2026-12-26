import random, os
CSS = """
*{box-sizing:border-box;margin:0;padding:0}
html,body{width:1280px;height:640px;overflow:hidden}
body{font-family:'Segoe UI Variable Display','Segoe UI',system-ui,sans-serif;color:#e8eef6;
 background:radial-gradient(900px 520px at 82% 40%,VAR_GLOW,transparent 70%),linear-gradient(135deg,#0b1220 0%,#111a2c 55%,#0d1524 100%);position:relative}
body:before{content:'';position:absolute;inset:0;background-image:linear-gradient(rgba(255,255,255,.035) 1px,transparent 1px),linear-gradient(90deg,rgba(255,255,255,.035) 1px,transparent 1px);background-size:40px 40px;
 -webkit-mask-image:linear-gradient(90deg,transparent,#000 60%);}
.left{position:absolute;left:72px;top:0;bottom:0;width:560px;display:flex;flex-direction:column;justify-content:center}
.kicker{font:600 15px 'Cascadia Code','Consolas',monospace;letter-spacing:.18em;text-transform:uppercase;color:VAR_ACC;margin-bottom:22px}
h1{font-size:78px;line-height:1;font-weight:700;letter-spacing:-.03em}
h1 b{color:VAR_ACC;font-weight:700}
.what{margin-top:26px;font-size:25px;line-height:1.35;color:#b9c6d8;font-weight:400}
.joke{margin-top:26px;font-size:21px;line-height:1.4;color:#e8eef6;font-style:italic;border-left:3px solid VAR_ACC;padding-left:16px}
.foot{position:absolute;left:72px;bottom:38px;font:500 14px 'Cascadia Code','Consolas',monospace;color:#6f7f96;letter-spacing:.08em}
.art{position:absolute;right:56px;top:70px;width:520px;height:500px}
.card{position:absolute;background:rgba(20,30,48,.92);border:1px solid rgba(255,255,255,.10);border-radius:18px;box-shadow:0 24px 60px rgba(0,0,0,.45)}
.mono{font-family:'Cascadia Code','Consolas',monospace}
.chip{display:inline-block;padding:4px 10px;border-radius:999px;font:600 13px 'Cascadia Code','Consolas',monospace}
"""
def page(slug, acc, glow, kicker, title, what, joke, art):
    css = CSS.replace('VAR_ACC', acc).replace('VAR_GLOW', glow)
    html = f"<!doctype html><meta charset='utf-8'><style>{css}</style><body><div class='left'><div class='kicker'>{kicker}</div><h1>{title}</h1><p class='what'>{what}</p><p class='joke'>{joke}</p></div><div class='foot'>DrSvyR</div><div class='art'>{art}</div></body>"
    open(slug + '.html', 'w', encoding='utf-8').write(html)

# 1 svysegment
random.seed(7)
def blob(cx, cy, col, n, r):
    dots = ''.join(f"<circle cx='{cx+random.gauss(0,r):.0f}' cy='{cy+random.gauss(0,r*.8):.0f}' r='{random.choice([6,7,8,9])}' fill='{col}' opacity='{random.choice([.75,.9,1])}'/>" for _ in range(n))
    return f"<ellipse cx='{cx}' cy='{cy}' rx='{r*2.6}' ry='{r*2.2}' fill='{col}' opacity='.10'/><ellipse cx='{cx}' cy='{cy}' rx='{r*2.6}' ry='{r*2.2}' fill='none' stroke='{col}' stroke-opacity='.55' stroke-dasharray='5 7' stroke-width='1.5'/>" + dots
art = "<svg viewBox='0 0 520 500' width='520' height='500'>" + blob(140,150,'#2dd4bf',22,34) + blob(370,190,'#fbbf24',18,30) + blob(230,370,'#f472b6',20,32) + \
 "<circle cx='420' cy='400' r='8' fill='#94a3b8'/><path d='M430 392 q22 -18 34 -40' stroke='#94a3b8' stroke-width='1.5' fill='none'/>" \
 "<text x='380' y='338' fill='#cbd5e1' font-size='17' font-family='Cascadia Code,Consolas,monospace'>still deciding</text>" \
 "<text x='96' y='60' fill='#2dd4bf' font-size='16' font-weight='600' font-family='Cascadia Code,Consolas,monospace'>Type A · 38% ± 4</text>" \
 "<text x='318' y='108' fill='#fbbf24' font-size='16' font-weight='600' font-family='Cascadia Code,Consolas,monospace'>Type B · 29% ± 4</text>" \
 "<text x='150' y='470' fill='#f472b6' font-size='16' font-weight='600' font-family='Cascadia Code,Consolas,monospace'>Type C · 33% ± 5</text></svg>"
page('svysegment', '#2dd4bf', 'rgba(45,212,191,.16)', 'Respondent types · weighted latent classes', "svy<b>segment</b>",
     "Finds the few kinds of respondent hiding in a battery of survey questions, with honest intervals.",
     "Everyone is unique. Statistically, there are about three of you.", art)

# 2 QuestionR
art = """<div class='card' style='left:10px;top:40px;width:490px;padding:30px 32px;transform:rotate(-2deg)'>
<div class='mono' style='color:#fb7185;font-size:14px;font-weight:600;letter-spacing:.1em'>Q7 · DRAFT</div>
<div style='font-size:25px;line-height:1.4;margin-top:14px;color:#e8eef6'>Don't you agree that our <span style='text-decoration:line-through;text-decoration-color:#fb7185;text-decoration-thickness:3px'>excellent</span> staff were helpful <span style='background:rgba(251,113,133,.22);border-bottom:2px wavy #fb7185'>and fast</span>?</div>
<div style='margin-top:22px;font-size:20px;color:#b9c6d8;line-height:1.9'>◯ Yes<br>◯ Absolutely<br>◯ Strongly yes</div></div>
<div style='position:absolute;right:0;top:330px;transform:rotate(3deg);display:flex;flex-direction:column;gap:10px;align-items:flex-end'>
<span class='chip' style='background:#fb7185;color:#1a0b10;font-size:16px;padding:7px 14px'>leading</span>
<span class='chip' style='background:#fbbf24;color:#1f1503;font-size:16px;padding:7px 14px'>double-barrelled</span>
<span class='chip' style='background:#a78bfa;color:#140b2a;font-size:16px;padding:7px 14px'>where is "no"?</span></div>"""
page('QuestionR', '#fb7185', 'rgba(251,113,133,.15)', 'Questionnaire drafting and review', "Question<b>R</b>",
     "Drafts survey items and reviews a questionnaire for the wording problems that bend answers.",
     "Do you agree, or strongly agree, that this question is leading?", art)

# 3 Surv_ExpeRt
art = """<div class='card' style='right:0;top:30px;max-width:380px;padding:18px 22px;background:#1d4ed8;border-color:#3b82f6;border-bottom-right-radius:4px;font-size:22px'>Can I just ignore the weights?</div>
<div class='card' style='left:0;top:140px;width:430px;padding:20px 24px;border-bottom-left-radius:4px;font-size:22px;line-height:1.4'>You can. Your margin of error can't.<div class='mono' style='margin-top:14px;font-size:15px;color:#7dd3fc'>deff = 1 + cv² (weights) &nbsp;[S1]</div></div>
<div class='card' style='right:0;top:300px;max-width:380px;padding:18px 22px;background:#1d4ed8;border-color:#3b82f6;border-bottom-right-radius:4px;font-size:22px'>Fine. Estimate it properly.</div>
<div class='card' style='left:0;top:395px;width:430px;padding:18px 24px;border-bottom-left-radius:4px;display:flex;align-items:center;gap:16px'><div style='font-size:38px;font-weight:700;color:#7dd3fc'>41.8%</div><div style='font-size:20px;color:#b9c6d8'>± 3.1 &nbsp;·&nbsp; design approved</div></div>"""
page('SurvAI', '#7dd3fc', 'rgba(56,189,248,.15)', 'One chat · questions and estimates', "Surv_Expe<b>R</b>t",
     "A survey methodology assistant: ask it a question, or hand it a file and get estimates you can defend.",
     "It has read the technical report. Yes, all of it. Even the appendix.", art)

# 4 Surv_estimatoR
rows = [('Overall', 250, 26), ('Urban', 285, 40), ('Rural', 205, 52), ('Age 18–24', 300, 150)]
svg = "<svg viewBox='0 0 520 500' width='520' height='500'><line x1='150' y1='60' x2='150' y2='420' stroke='rgba(255,255,255,.18)'/>"
for i, (lab, x, w) in enumerate(rows):
    y = 110 + i * 90; col = '#fbbf24' if i < 3 else '#fb7185'
    svg += f"<text x='136' y='{y+6}' text-anchor='end' fill='#b9c6d8' font-size='18' font-family='Segoe UI'>{lab}</text><line x1='{x-w}' y1='{y}' x2='{x+w}' y2='{y}' stroke='{col}' stroke-width='4' stroke-linecap='round'/><line x1='{x-w}' y1='{y-10}' x2='{x-w}' y2='{y+10}' stroke='{col}' stroke-width='4' stroke-linecap='round'/><line x1='{x+w}' y1='{y-10}' x2='{x+w}' y2='{y+10}' stroke='{col}' stroke-width='4' stroke-linecap='round'/><circle cx='{x}' cy='{y}' r='10' fill='{col}'/>"
svg += "<text x='300' y='426' text-anchor='middle' fill='#fb7185' font-size='17' font-family='Cascadia Code,Consolas,monospace'>n = 12. Brave.</text><text x='150' y='48' fill='#6f7f96' font-size='14' font-family='Cascadia Code,Consolas,monospace'>estimate, 95% interval</text></svg>"
page('Surv_estimatoR', '#fbbf24', 'rgba(251,191,36,.13)', 'Design-based means and proportions', "Surv_estimato<b>R</b>",
     "Means and proportions from a survey file, with a margin of error that respects how the sample was drawn.",
     "The ± you were hoping to skip.", svg)

# 5 SurvAI_Expert
spines = [('#7c3aed', 58, 300, 'Sampling'), ('#2563eb', 50, 340, 'Weighting'), ('#0d9488', 64, 280, 'Variance'), ('#d97706', 46, 320, 'Nonresponse'), ('#db2777', 56, 250, 'Questionnaires')]
x = 20; svg = "<svg viewBox='0 0 520 500' width='520' height='500'>"
for col, w, h, lab in spines:
    y = 430 - h
    svg += f"<rect x='{x}' y='{y}' width='{w}' height='{h}' rx='6' fill='{col}'/><rect x='{x}' y='{y+18}' width='{w}' height='4' fill='rgba(255,255,255,.35)'/><text transform='translate({x+w/2+6},{y+h-22}) rotate(-90)' fill='#fff' font-size='19' font-weight='600' font-family='Segoe UI'>{lab}</text>"
    x += w + 8
svg += "<rect x='10' y='430' width='330' height='8' rx='4' fill='rgba(255,255,255,.25)'/></svg>"
art = svg + """<div class='card' style='right:0;top:0px;width:230px;padding:16px 20px;font-size:21px;border-bottom-left-radius:4px'>Says who?</div>
<div class='card' style='right:0;top:84px;width:230px;padding:16px 20px;font-size:21px;background:#5b21b6;border-color:#8b5cf6;border-bottom-right-radius:4px'>Says <span class='mono' style='font-size:17px'>[S1]</span>, page 214.</div>"""
page('SurvAI_Expert', '#a78bfa', 'rgba(167,139,250,.15)', 'Answers from a library, with sources', "SurvAI <b>Expert</b>",
     "Answers survey methodology questions from a library of thousands of passages, formulas and code examples.",
     "Citations, not vibes.", art)

# 6 store
svg = "<svg viewBox='0 0 520 500' width='520' height='500'>"
for i, col in enumerate(['#0ea5e9', '#0284c7', '#0369a1']):
    y = 130 + i * 92
    svg += f"<path d='M110 {y} v70 a150 34 0 0 0 300 0 v-70' fill='{col}' opacity='.9'/><ellipse cx='260' cy='{y}' rx='150' ry='34' fill='{col}'/><ellipse cx='260' cy='{y}' rx='150' ry='34' fill='rgba(255,255,255,.18)'/>"
svg += "<text x='260' y='138' text-anchor='middle' fill='#e0f2fe' font-size='19' font-weight='600' font-family='Cascadia Code,Consolas,monospace'>passages</text><text x='260' y='262' text-anchor='middle' fill='#e0f2fe' font-size='19' font-weight='600' font-family='Cascadia Code,Consolas,monospace'>formulas</text><text x='260' y='354' text-anchor='middle' fill='#e0f2fe' font-size='19' font-weight='600' font-family='Cascadia Code,Consolas,monospace'>code</text></svg>"
art = svg + "<div class='card mono' style='left:250px;top:20px;white-space:nowrap;padding:12px 16px;font-size:16px;color:#7dd3fc;transform:rotate(4deg)'>search: \"design effect\"</div><div class='card mono' style='left:20px;top:420px;padding:12px 16px;font-size:16px;color:#bae6fd;transform:rotate(-3deg)'>37 matches, 0 opinions</div>"
page('store', '#38bdf8', 'rgba(14,165,233,.15)', 'The knowledge store', "The <b>store</b>",
     "The survey methodology library the tools read: passages, formulas and code, searchable by word and by meaning.",
     "Nine thousand passages walk into a database. All of them come out cited.", art)

# 7 template
d = "border:2px dashed rgba(52,211,153,.7);border-radius:12px;position:absolute"
art = f"""<div style='{d};left:20px;top:40px;width:480px;height:46px'></div>
<div style='{d};left:20px;top:104px;width:300px;height:110px'></div><div style='{d};left:20px;top:232px;width:300px;height:110px'></div><div style='{d};left:20px;top:360px;width:300px;height:90px'></div>
<div style='{d};left:338px;top:104px;width:162px;height:346px'></div>
<div class='mono' style='position:absolute;left:36px;top:54px;color:#6ee7b7;font-size:15px'>Start here · Tool · Methodology</div>
<div class='mono' style='position:absolute;left:36px;top:118px;color:#6ee7b7;font-size:15px'>card</div><div class='mono' style='position:absolute;left:36px;top:246px;color:#6ee7b7;font-size:15px'>card</div><div class='mono' style='position:absolute;left:36px;top:374px;color:#6ee7b7;font-size:15px'>result</div><div class='mono' style='position:absolute;left:354px;top:118px;color:#6ee7b7;font-size:15px'>chat</div>
<div style='position:absolute;left:150px;top:190px;transform:rotate(-12deg);border:5px solid #34d399;color:#34d399;border-radius:14px;padding:10px 26px;font:800 44px "Segoe UI";letter-spacing:.06em;background:rgba(11,18,32,.85)'>COPY ME</div>"""
page('template', '#34d399', 'rgba(52,211,153,.13)', 'The starting point for a new tool', "The <b>template</b>",
     "A small working tool and the shared pieces every DrSvyR tool is built from: shell, chat, fields, report.",
     "Copy it. Rename it. Do not touch the shared files. We will know.", art)
