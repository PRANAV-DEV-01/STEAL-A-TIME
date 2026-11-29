"""Build the STEAL A TIME presentation deck.

Outputs:
  docs/steal-time-presentation.pptx  (editable PowerPoint)
  docs/presentation.html             (browser/print deck)

Requires: python-pptx  (python -m pip install python-pptx)
"""

from __future__ import annotations

import html
from pathlib import Path

from pptx import Presentation
from pptx.chart.data import ChartData
from pptx.dml.color import RGBColor
from pptx.enum.chart import XL_CHART_TYPE, XL_LEGEND_POSITION
from pptx.enum.shapes import MSO_CONNECTOR, MSO_SHAPE
from pptx.enum.text import MSO_ANCHOR, PP_ALIGN
from pptx.util import Inches, Pt

ROOT = Path(__file__).resolve().parents[1]
PPTX_OUT = ROOT / "docs" / "steal-time-presentation.pptx"
HTML_OUT = ROOT / "docs" / "presentation.html"

RESEARCH_URL = (
    "https://www.google.com/search?kgmid=%2Fhkb%2FCg4KCGxhbmd1YWdlEgJlbgoSCgR0eXBl"
    "EgpWSURFT19HQU1FChkKC2VudGl0eV9uYW1lEgpzdGVhbCB0aW1l&q=Roblox+%22Steal+Time%22"
    "+Games+Game+Mechanic+%26+Genre"
)


def c(value: str) -> RGBColor:
    return RGBColor.from_string(value.lstrip("#"))


BG = c("0F172A")
PANEL = c("14213A")
PANEL2 = c("1B2B48")
CYAN = c("06B6D4")
GOLD = c("F59E0B")
TEXT = c("E6EDF7")
MUTED = c("94A3B8")
GREEN = c("22C55E")
RED = c("EF4444")
PURPLE = c("8B5CF6")
WHITE = c("FFFFFF")

SLIDE_W = 13.333
SLIDE_H = 7.5

TOTAL_SLIDES = 10
html_slides: list[str] = []


def check_bullets(bullets: list[str]) -> None:
    for bullet in bullets:
        count = len(bullet.split())
        if count > 14:
            raise AssertionError(f"Bullet has {count} words (max 14): {bullet}")


# ---------------------------------------------------------------------------
# PowerPoint helpers
# ---------------------------------------------------------------------------

def background(slide, color: RGBColor = BG) -> None:
    slide.background.fill.solid()
    slide.background.fill.fore_color.rgb = color


def textbox(
    slide,
    text: str,
    x: float,
    y: float,
    w: float,
    h: float,
    size: float = 16,
    color: RGBColor = TEXT,
    bold: bool = False,
    align=PP_ALIGN.LEFT,
    valign=MSO_ANCHOR.TOP,
    font: str = "Arial",
):
    box = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    frame = box.text_frame
    frame.clear()
    frame.word_wrap = True
    frame.margin_left = 0
    frame.margin_right = 0
    frame.margin_top = 0
    frame.margin_bottom = 0
    frame.vertical_anchor = valign
    para = frame.paragraphs[0]
    para.alignment = align
    run = para.add_run()
    run.text = text
    run.font.name = font
    run.font.size = Pt(size)
    run.font.bold = bold
    run.font.color.rgb = color
    return box


def bullets(
    slide,
    items: list[str],
    x: float,
    y: float,
    w: float,
    h: float,
    size: float = 15,
    color: RGBColor = TEXT,
    marker: str = "›",
    gap: float = 8,
):
    check_bullets(items)
    box = slide.shapes.add_textbox(Inches(x), Inches(y), Inches(w), Inches(h))
    frame = box.text_frame
    frame.clear()
    frame.word_wrap = True
    frame.margin_left = 0
    frame.margin_right = 0
    frame.margin_top = 0
    frame.margin_bottom = 0
    for index, item in enumerate(items):
        para = frame.paragraphs[0] if index == 0 else frame.add_paragraph()
        para.space_after = Pt(gap)
        marker_run = para.add_run()
        marker_run.text = f"{marker}  "
        marker_run.font.name = "Arial"
        marker_run.font.size = Pt(size)
        marker_run.font.bold = True
        marker_run.font.color.rgb = CYAN if marker == "›" else GOLD
        run = para.add_run()
        run.text = item
        run.font.name = "Arial"
        run.font.size = Pt(size)
        run.font.color.rgb = color
    return box


def shape(slide, kind, x, y, w, h, fill=PANEL, line=None, line_width=1.0, radius=False):
    shp = slide.shapes.add_shape(kind, Inches(x), Inches(y), Inches(w), Inches(h))
    if fill is None:
        shp.fill.background()
    else:
        shp.fill.solid()
        shp.fill.fore_color.rgb = fill
    if line is None:
        shp.line.fill.background()
    else:
        shp.line.color.rgb = line
        shp.line.width = Pt(line_width)
    return shp


def line(slide, x1, y1, x2, y2, color=CYAN, width=1.5):
    connector = slide.shapes.add_connector(
        MSO_CONNECTOR.STRAIGHT, Inches(x1), Inches(y1), Inches(x2), Inches(y2)
    )
    connector.line.color.rgb = color
    connector.line.width = Pt(width)
    return connector


def arrow(slide, x, y, w=0.36, h=0.18, color=CYAN):
    return shape(slide, MSO_SHAPE.RIGHT_ARROW, x, y, w, h, fill=color)


def card(slide, x, y, w, h, title, lines, accent=CYAN, title_size=16, body_size=13):
    shape(slide, MSO_SHAPE.ROUNDED_RECTANGLE, x, y, w, h, fill=PANEL, line=accent, line_width=1.2)
    shape(slide, MSO_SHAPE.RECTANGLE, x, y, 0.07, h, fill=accent)
    textbox(slide, title, x + 0.22, y + 0.16, w - 0.4, 0.34, size=title_size, color=accent, bold=True)
    bullets(slide, lines, x + 0.22, y + 0.62, w - 0.42, h - 0.76, size=body_size, gap=7)


def header(slide, title: str, kicker: str, number: int):
    background(slide)
    textbox(slide, title.upper(), 0.7, 0.42, 11.9, 0.55, size=31, color=TEXT, bold=True)
    textbox(slide, kicker, 0.72, 1.06, 11.8, 0.32, size=12.5, color=CYAN, bold=True)
    shape(slide, MSO_SHAPE.RECTANGLE, 0.7, 1.5, 1.15, 0.055, fill=GOLD)
    footer(slide, number)


def footer(slide, number: int, note: str = "STEAL A TIME · SERVER-AUTHORITATIVE DESIGN"):
    textbox(slide, note, 0.7, 7.12, 10.5, 0.2, size=8.5, color=MUTED)
    textbox(slide, f"{number:02d} / {TOTAL_SLIDES:02d}", 11.8, 7.1, 0.85, 0.22, size=8.5, color=MUTED, align=PP_ALIGN.RIGHT)


def node(slide, x, y, w, h, label, sub="", accent=CYAN, size=15):
    shape(slide, MSO_SHAPE.ROUNDED_RECTANGLE, x, y, w, h, fill=PANEL2, line=accent, line_width=1.3)
    textbox(slide, label, x + 0.08, y + 0.12, w - 0.16, 0.32, size=size, color=WHITE, bold=True, align=PP_ALIGN.CENTER)
    if sub:
        textbox(slide, sub, x + 0.08, y + 0.48, w - 0.16, 0.28, size=9.5, color=MUTED, align=PP_ALIGN.CENTER)


def metric(slide, x, y, w, value, label, accent):
    textbox(slide, value, x, y, w, 0.55, size=31, color=accent, bold=True, align=PP_ALIGN.CENTER)
    textbox(slide, label, x, y + 0.6, w, 0.3, size=10.5, color=MUTED, align=PP_ALIGN.CENTER)


# ---------------------------------------------------------------------------
# HTML helpers
# ---------------------------------------------------------------------------

def h(text: str) -> str:
    return html.escape(text)


def hbullets(items: list[str], cls: str = "") -> str:
    check_bullets(items)
    lis = "".join(f"<li>{h(item)}</li>" for item in items)
    return f'<ul class="bullets {cls}">{lis}</ul>'


def hslide(title: str, kicker: str, number: int, body: str, note: str = "") -> None:
    footer = f'<span>{h(note or "SERVER-AUTHORITATIVE DESIGN")}</span><span>{number:02d} / {TOTAL_SLIDES:02d}</span>'
    html_slides.append(
        f"""
<section class="slide">
  <div class="slide-head">
    <h2>{h(title)}</h2>
    <p class="kicker">{h(kicker)}</p>
  </div>
  <div class="slide-body">{body}</div>
  <footer>{footer}</footer>
</section>"""
    )


CSS = r"""
:root {
  --bg:#0F172A; --panel:#14213A; --panel2:#1B2B48;
  --cyan:#06B6D4; --gold:#F59E0B; --text:#E6EDF7;
  --muted:#94A3B8; --green:#22C55E; --red:#EF4444; --purple:#8B5CF6;
}
* { box-sizing:border-box; }
html,body { margin:0; height:100%; background:#070C17; color:var(--text);
  font-family:Arial,Helvetica,sans-serif; }
.deck { width:100vw; height:100vh; overflow:hidden; position:relative; }
.slide { position:absolute; inset:0; padding:44px 62px 40px; background:var(--bg);
  display:none; grid-template-rows:auto 1fr auto; overflow:hidden; }
.slide.active { display:grid; }
.slide::before { content:""; position:absolute; right:-140px; top:-150px;
  width:430px; height:430px; border-radius:50%; border:1px solid rgba(6,182,212,.16); }
.slide::after { content:""; position:absolute; right:-80px; top:-90px;
  width:290px; height:290px; border-radius:50%; border:1px solid rgba(245,158,11,.12); }
.slide-head { position:relative; z-index:1; }
.slide-head h2 { margin:0; font-size:34px; letter-spacing:.5px; font-weight:900; text-transform:uppercase; }
.slide-head .kicker { margin:8px 0 0; color:var(--cyan); font-weight:700; font-size:13px; letter-spacing:.7px; }
.slide-head::after { content:""; display:block; width:74px; height:4px; margin-top:12px; background:var(--gold); }
.slide-body { position:relative; z-index:1; margin-top:22px; min-height:0; }
footer { position:relative; z-index:1; display:flex; justify-content:space-between;
  color:var(--muted); font-size:10px; letter-spacing:.6px; border-top:1px solid rgba(148,163,184,.18); padding-top:10px; }
.bullets { list-style:none; padding:0; margin:0; display:grid; gap:9px; }
.bullets li { position:relative; padding-left:20px; font-size:15px; line-height:1.32; color:var(--text); }
.bullets li::before { content:"›"; position:absolute; left:0; color:var(--cyan); font-weight:900; }
.bullets.gold li::before { content:"◆"; color:var(--gold); font-size:9px; top:3px; }
.grid3 { display:grid; grid-template-columns:repeat(3,1fr); gap:18px; }
.card { background:var(--panel); border:1px solid rgba(6,182,212,.35); border-left:4px solid var(--cyan);
  border-radius:12px; padding:18px; min-height:210px; }
.card.gold { border-color:rgba(245,158,11,.35); border-left-color:var(--gold); }
.card.purple { border-color:rgba(139,92,246,.35); border-left-color:var(--purple); }
.card h3 { margin:0 0 14px; color:var(--cyan); font-size:16px; letter-spacing:.7px; }
.card.gold h3 { color:var(--gold); } .card.purple h3 { color:#C4B5FD; }
.metric { font-size:32px; font-weight:900; color:var(--cyan); }
.metric.gold { color:var(--gold); } .metric.purple { color:#C4B5FD; }
.metric-label { color:var(--muted); font-size:11px; margin:4px 0 14px; }
.flow { display:flex; align-items:center; gap:0; margin:8px 0 26px; }
.flow .node { flex:1; background:var(--panel2); border:1px solid var(--cyan); border-radius:10px;
  padding:12px 8px; text-align:center; }
.flow .node b { display:block; font-size:14px; }
.flow .node span { display:block; color:var(--muted); font-size:10px; margin-top:5px; }
.flow .arw { width:26px; text-align:center; color:var(--gold); font-size:18px; font-weight:900; }
.map { position:relative; height:330px; border:1px solid rgba(148,163,184,.16); border-radius:14px;
  background:radial-gradient(circle at 50% 50%, rgba(6,182,212,.10), transparent 40%); }
.map .hub { position:absolute; left:50%; top:50%; transform:translate(-50%,-50%);
  width:138px; height:138px; border-radius:50%; border:2px solid var(--cyan);
  background:rgba(6,182,212,.12); display:grid; place-items:center; text-align:center; }
.map .hub b { font-size:13px; } .map .hub span { display:block; color:var(--muted); font-size:10px; }
.zone { position:absolute; background:var(--panel); border:1px solid rgba(148,163,184,.35);
  border-radius:8px; padding:6px 9px; font-size:10.5px; white-space:nowrap; }
.zone.gold { border-color:rgba(245,158,11,.55); color:#FDE68A; }
.zone.cyan { border-color:rgba(6,182,212,.55); color:#A5F3FC; }
.zone.purple { border-color:rgba(139,92,246,.55); color:#DDD6FE; }
.ladder { display:flex; gap:8px; margin-top:20px; }
.rarity { flex:1; padding:8px; text-align:center; border-radius:6px; font-size:10px; font-weight:800; }
.r1{background:#334155}.r2{background:#0E7490}.r3{background:#7C3AED}.r4{background:#B45309}.r5{background:#BE185D}.r6{background:#E2E8F0;color:#0F172A}
.pipeline { display:flex; gap:0; align-items:stretch; margin-bottom:24px; }
.pipeline .step { flex:1; background:var(--panel2); border-top:3px solid var(--cyan); padding:12px 6px; text-align:center; }
.pipeline .step b { display:block; font-size:12px; }
.pipeline .step span { display:block; color:var(--muted); font-size:9px; margin-top:5px; }
.pipeline .arw { width:20px; display:grid; place-items:center; color:var(--gold); font-weight:900; }
.tree { background:var(--panel); border:1px solid rgba(148,163,184,.2); border-radius:12px; padding:16px;
  font-family:Consolas,monospace; font-size:12px; line-height:1.8; }
.tree .t1 { color:var(--cyan); font-weight:700; } .tree .t2 { color:#CBD5E1; padding-left:16px; }
.tree .t3 { color:var(--muted); padding-left:32px; }
.arch { display:grid; gap:12px; }
.arch .abox { background:var(--panel2); border:1px solid var(--cyan); border-radius:9px;
  padding:12px; font-size:12px; text-align:center; }
.arch .down { text-align:center; color:var(--gold); }
.timeline { position:relative; height:300px; }
.timeline .rail { position:absolute; left:5%; right:5%; top:150px; height:3px; background:var(--cyan); }
.tpoint { position:absolute; top:0; width:19%; height:100%; text-align:center; }
.tpoint .dot { position:absolute; left:50%; top:141px; transform:translateX(-50%);
  width:18px; height:18px; border-radius:50%; background:var(--gold); border:3px solid var(--bg); }
.tpoint .when { position:absolute; left:0; top:104px; width:100%; font-size:11px;
  color:var(--gold); font-weight:900; letter-spacing:.6px; }
.tpoint .what { position:absolute; left:-8%; top:22px; width:116%; font-size:13px; line-height:1.3; }
.tpoint.below .when { top:170px; } .tpoint.below .what { top:200px; margin-top:0; }
.loops { display:grid; grid-template-columns:1fr 1fr; gap:24px; }
.loop { position:relative; height:290px; border:1px solid rgba(148,163,184,.18); border-radius:50%;
  display:grid; place-items:center; }
.loop::before { content:""; position:absolute; inset:28px; border-radius:50%;
  border:2px dashed rgba(6,182,212,.45); }
.loop.goldloop::before { border-color:rgba(245,158,11,.45); }
.loop .center { z-index:1; background:var(--bg); padding:10px 18px; border-radius:20px;
  border:1px solid var(--cyan); font-weight:900; font-size:13px; color:var(--cyan); }
.loop.goldloop .center { border-color:var(--gold); color:var(--gold); }
.loop .chip { position:absolute; background:var(--panel2); border:1px solid rgba(148,163,184,.35);
  border-radius:20px; padding:6px 10px; font-size:10px; }
.pie { width:280px; height:280px; border-radius:50%;
  background:conic-gradient(var(--cyan) 0 70%, var(--gold) 70% 85%, var(--purple) 85% 95%, var(--green) 95% 100%);
  border:8px solid var(--panel); box-shadow:0 0 0 1px rgba(148,163,184,.25); }
.legend { display:grid; gap:8px; font-size:12px; }
.legend div { display:flex; align-items:center; gap:8px; }
.swatch { width:12px; height:12px; border-radius:3px; }
.title-slide { grid-template-rows:none; display:grid; place-items:center start; }
.title-slide .hero { display:grid; grid-template-columns:1.4fr .6fr; align-items:center; gap:30px; width:100%; }
.title-slide h1 { font-size:72px; line-height:.92; margin:0; letter-spacing:-2px; font-weight:900; }
.title-slide h1 em { color:var(--gold); font-style:normal; }
.title-slide .sub { color:var(--cyan); font-size:18px; font-weight:800; margin:22px 0 8px; letter-spacing:.5px; }
.title-slide .desc { color:var(--muted); font-size:14px; max-width:620px; line-height:1.5; }
.icon { position:relative; height:300px; }
.icon .clock { position:absolute; inset:18px; border:3px solid var(--cyan); border-radius:50%; opacity:.75; }
.icon .clock::after { content:""; position:absolute; left:50%; top:50%; width:44%; height:2px;
  background:var(--cyan); transform-origin:left center; transform:rotate(-35deg); }
.icon .blade { position:absolute; left:47%; top:14%; width:16px; height:170px; background:linear-gradient(#E6EDF7,#06B6D4);
  transform:rotate(42deg); border-radius:3px; box-shadow:0 0 24px rgba(6,182,212,.45); }
.icon .guard { position:absolute; left:39%; top:61%; width:86px; height:12px; background:var(--gold); transform:rotate(42deg); border-radius:6px; }
.icon .handle { position:absolute; left:52%; top:69%; width:13px; height:60px; background:#64748B; transform:rotate(42deg); border-radius:4px; }
.icon .pommel { position:absolute; left:60%; top:81%; width:24px; height:24px; border-radius:50%; background:var(--gold); }
a { color:var(--cyan); }
.controls { position:fixed; right:18px; bottom:14px; z-index:20; display:flex; gap:8px; }
.controls button { background:var(--panel2); color:var(--text); border:1px solid var(--cyan);
  border-radius:6px; padding:6px 12px; cursor:pointer; font-weight:700; }
@media print {
  html,body { height:auto; background:#fff; }
  .deck { width:auto; height:auto; overflow:visible; }
  .slide { display:grid !important; position:relative; page-break-after:always; width:100%; height:100vh; }
  .controls { display:none; }
}
"""


JS = r"""
let idx = 0;
const slides = [...document.querySelectorAll('.slide')];
function show(n) {
  idx = (n + slides.length) % slides.length;
  slides.forEach((s, i) => s.classList.toggle('active', i === idx));
}
document.addEventListener('keydown', e => {
  if (['ArrowRight','ArrowDown',' ','PageDown'].includes(e.key)) { e.preventDefault(); show(idx + 1); }
  if (['ArrowLeft','ArrowUp','PageUp'].includes(e.key)) { e.preventDefault(); show(idx - 1); }
  if (e.key === 'Home') show(0);
  if (e.key === 'End') show(slides.length - 1);
});
document.getElementById('prev').onclick = () => show(idx - 1);
document.getElementById('next').onclick = () => show(idx + 1);
show(0);
"""


# ---------------------------------------------------------------------------
# Slides
# ---------------------------------------------------------------------------

prs = Presentation()
prs.slide_width = Inches(SLIDE_W)
prs.slide_height = Inches(SLIDE_H)
blank = prs.slide_layouts[6]


def new():
    return prs.slides.add_slide(blank)


# Slide 1 — title
s = new()
background(s)
shape(s, MSO_SHAPE.RECTANGLE, 0, 0, 0.16, SLIDE_H, fill=GOLD)
shape(s, MSO_SHAPE.OVAL, 9.1, 0.85, 3.5, 3.5, fill=None, line=CYAN, line_width=2)
shape(s, MSO_SHAPE.OVAL, 9.55, 1.3, 2.6, 2.6, fill=None, line=GOLD, line_width=1.2)
textbox(s, "STEAL", 0.85, 1.55, 7.9, 1.15, size=66, color=TEXT, bold=True)
textbox(s, "A TIME", 0.85, 2.62, 7.9, 1.15, size=66, color=GOLD, bold=True)
textbox(s, "ANATOMY OF A VIRAL ROBLOX PVP GAME", 0.9, 4.12, 8.0, 0.4, size=17, color=CYAN, bold=True)
textbox(s, "Core mechanics · Roblox Studio architecture · player retention loops", 0.9, 4.62, 8.0, 0.5, size=14, color=MUTED)
link = textbox(s, "Genre research: Roblox “Steal Time” results · 29 Nov 2026", 0.9, 5.45, 7.5, 0.35, size=11, color=CYAN)
link.text_frame.paragraphs[0].runs[0].hyperlink.address = RESEARCH_URL
textbox(s, "SERVER-AUTHORITATIVE BUILD · 29 NOV 2026", 0.9, 6.6, 8.0, 0.3, size=10, color=MUTED)
# low-poly sword
blade = shape(s, MSO_SHAPE.RECTANGLE, 10.15, 1.35, 0.2, 2.25, fill=TEXT)
blade.rotation = 42
guard = shape(s, MSO_SHAPE.RECTANGLE, 9.72, 3.28, 1.0, 0.14, fill=GOLD)
guard.rotation = 42
handle = shape(s, MSO_SHAPE.RECTANGLE, 10.45, 3.62, 0.16, 0.8, fill=c("64748B"))
handle.rotation = 42
shape(s, MSO_SHAPE.OVAL, 11.05, 4.17, 0.28, 0.28, fill=GOLD)
footer(s, 1)

html_slides.append(
    f"""
<section class="slide title-slide">
  <div class="hero">
    <div>
      <h1>STEAL<br><em>A TIME</em></h1>
      <p class="sub">ANATOMY OF A VIRAL ROBLOX PVP GAME</p>
      <p class="desc">Core mechanics · Roblox Studio architecture · player retention loops.<br>
      Server-authoritative build · 29 Nov 2026</p>
      <p class="desc"><a href="{h(RESEARCH_URL)}" target="_blank" rel="noopener">Genre research: Roblox “Steal Time” results</a></p>
    </div>
    <div class="icon"><div class="clock"></div><div class="blade"></div><div class="guard"></div><div class="handle"></div><div class="pommel"></div></div>
  </div>
  <footer><span>SERVER-AUTHORITATIVE DESIGN</span><span>01 / {TOTAL_SLIDES:02d}</span></footer>
</section>"""
)

# Slide 2 — core loop
s = new()
header(s, "The core loop", "Sixty seconds. One heist. One trip home.", 2)
flow = [
    ("HUB", "timer paused", CYAN),
    ("TRAVEL", "server gate", GOLD),
    ("STEAL", "server target", CYAN),
    ("RETURN", "proximity pad", GOLD),
    ("BANK / SPEND", "upgrade loop", CYAN),
]
for i, (label, sub, accent) in enumerate(flow):
    node(s, 0.62 + i * 2.52, 2.0, 2.05, 1.1, label, sub, accent)
    if i < len(flow) - 1:
        arrow(s, 2.74 + i * 2.52, 2.46, 0.28, 0.18, GOLD)
loop_bullets = [
    "Start with 60 seconds; the hub never drains it.",
    "Travel pads gate entry into danger zones.",
    "Steal from NPCs or players; server picks the target.",
    "Bank only what survives the trip home.",
    "Spend banked time; repeat with stronger swords.",
]
bullets(s, loop_bullets, 0.8, 3.85, 11.6, 2.6, size=16, gap=12)
hslide(
    "The core loop",
    "Sixty seconds. One heist. One trip home.",
    2,
    '<div class="flow">'
    + "".join(
        f'<div class="node"><b>{h(a)}</b><span>{h(b)}</span></div>'
        + ('<div class="arw">→</div>' if i < len(flow) - 1 else "")
        for i, (a, b, _) in enumerate(flow)
    )
    + "</div>"
    + hbullets(loop_bullets),
)

# Slide 3 — map
s = new()
header(s, "Spatial map", "Safe ring, danger perimeter, vertical secrets.", 3)
zones = [
    (1.0, 2.1, 1.65, "NPC Village · x1.0", CYAN),
    (1.15, 5.45, 1.55, "Training · safe", GREEN),
    (3.35, 1.25, 1.65, "Time Vaults · x1.25", PURPLE),
    (3.15, 4.1, 1.55, "Sky Parkour · sword", CYAN),
    (5.75, 5.95, 1.55, "Player City · x1.15", GOLD),
    (6.05, 0.35, 1.75, "Chrono · +75%", GOLD),
    (8.35, 2.0, 1.7, "Clockwork · +25%", CYAN),
    (10.65, 3.2, 1.65, "Moonlit · +35%", CYAN),
    (10.5, 5.2, 1.65, "Rift · +50%", PURPLE),
    (8.35, 6.05, 1.75, "Obsidian · +60%", GOLD),
]
cx, cy = 6.66, 4.12
for zx, zy, zw, label, accent in zones:
    line(s, cx, cy, zx + zw / 2, zy + 0.28, color=c("334155"), width=1)
shape(s, MSO_SHAPE.OVAL, cx - 0.95, cy - 0.95, 1.9, 1.9, fill=c("123246"), line=CYAN, line_width=2)
textbox(s, "TIME\nSANCTUARY", cx - 0.78, cy - 0.42, 1.56, 0.8, size=13, color=WHITE, bold=True, align=PP_ALIGN.CENTER)
for zx, zy, zw, label, accent in zones:
    shape(s, MSO_SHAPE.ROUNDED_RECTANGLE, zx, zy, zw, 0.56, fill=PANEL, line=accent, line_width=1)
    textbox(s, label, zx + 0.05, zy + 0.14, zw - 0.1, 0.3, size=9.5, color=WHITE, bold=True, align=PP_ALIGN.CENTER)
map_bullets = [
    "Safe hub ring anchors every travel and return pad.",
    "Twelve zones escalate decay, reward and multiplier.",
    "Risk peaks at Chrono Summit with +75% time.",
    "Return pads require real proximity, not client teleports.",
]
bullets(s, map_bullets, 0.75, 6.28, 11.9, 0.72, size=10.5, gap=2)
hslide(
    "Spatial map",
    "Safe ring, danger perimeter, vertical secrets.",
    3,
    '<div class="map"><div class="hub"><div><b>TIME SANCTUARY</b><span>safe hub ring</span></div></div>'
    + "".join(
        f'<div class="zone {"gold" if a == GOLD else "purple" if a == PURPLE else "cyan"}" '
        f'style="left:{x / SLIDE_W * 100:.1f}%;top:{y / 7.1 * 100:.1f}%">{h(t)}</div>'
        for x, y, _, t, a in zones
    )
    + "</div>"
    + hbullets(map_bullets),
)

# Slide 4 — combat and progression
s = new()
header(s, "Combat, swords, progression", "Every hit is resolved on the server.", 4)
card(s, 0.7, 1.92, 3.8, 3.5, "CLIENT REQUEST", [
    "Sword slash sends no target.",
    "Steal sends a target hint only.",
    "UI shows state; it never decides.",
], CYAN)
card(s, 4.75, 1.92, 3.8, 3.5, "SERVER RESOLVE", [
    "Distance, zone and cooldown checked.",
    "Nearest eligible target selected.",
    "Damage and time stolen are computed.",
], GOLD)
card(s, 8.8, 1.92, 3.8, 3.5, "PROGRESSION", [
    "Kills and steals advance quests.",
    "Crates use weighted RNG plus pity.",
    "Parkour awards the event sword.",
], PURPLE)
rarities = [("COMMON", c("334155")), ("RARE", c("0E7490")), ("EPIC", c("7C3AED")), ("LEGENDARY", c("B45309")), ("MYTHIC", c("BE185D")), ("DIVINE", c("E2E8F0"))]
for i, (label, color) in enumerate(rarities):
    x = 0.7 + i * 2.0
    shape(s, MSO_SHAPE.ROUNDED_RECTANGLE, x, 5.72, 1.82, 0.56, fill=color)
    textbox(s, label, x, 5.87, 1.82, 0.3, size=10, color=WHITE if color != c("E2E8F0") else BG, bold=True, align=PP_ALIGN.CENTER)
textbox(s, "Eight swords · config-driven stats · no client damage value trusted", 0.72, 6.52, 11.8, 0.3, size=12, color=MUTED)
html_slides.append(
    f"""
<section class="slide">
  <div class="slide-head"><h2>Combat, swords, progression</h2><p class="kicker">Every hit is resolved on the server.</p></div>
  <div class="slide-body">
    <div class="grid3">
      <div class="card"><h3>CLIENT REQUEST</h3>{hbullets([
        'Sword slash sends no target.', 'Steal sends a target hint only.', 'UI shows state; it never decides.'
      ])}</div>
      <div class="card gold"><h3>SERVER RESOLVE</h3>{hbullets([
        'Distance, zone and cooldown checked.', 'Nearest eligible target selected.', 'Damage and time stolen are computed.'
      ])}</div>
      <div class="card purple"><h3>PROGRESSION</h3>{hbullets([
        'Kills and steals advance quests.', 'Crates use weighted RNG plus pity.', 'Parkour awards the event sword.'
      ])}</div>
    </div>
    <div class="ladder">{''.join(f'<div class="rarity r{i+1}">{h(x)}</div>' for i,(x,_) in enumerate(rarities))}</div>
    <p class="desc" style="margin-top:18px;color:#94A3B8;font-size:12px">Eight swords · config-driven stats · no client damage value trusted</p>
  </div>
  <footer><span>SERVER-AUTHORITATIVE DESIGN</span><span>04 / {TOTAL_SLIDES:02d}</span></footer>
</section>"""
)

# Slide 5 — economy / social / prestige
s = new()
header(s, "Economy · social · prestige", "Time is currency, status and a clock.", 5)
info = [
    (0.7, "ECONOMY", "0.25%/hr", "low bank interest", GOLD, [
        "Banked time is the only purchase currency.",
        "Inflation shifts rewards from 0.80x to 1.10x.",
        "Purchases sink 5% of the configured cost.",
    ]),
    (4.75, "SOCIAL", "+50%", "friend boost cap", CYAN, [
        "Friends are read from Roblox server APIs.",
        "Group membership unlocks a free sword.",
        "Likes and follows are never client-trusted.",
    ]),
    (8.8, "PRESTIGE", "5 TIERS", "capped reset loop", PURPLE, [
        "Lived hours gate each prestige tier.",
        "Reset upgrades, bank and active time.",
        "Keep titles and capped permanent power.",
    ]),
]
for x, title, value, label, accent, lines in info:
    shape(s, MSO_SHAPE.ROUNDED_RECTANGLE, x, 1.95, 3.8, 4.25, fill=PANEL, line=accent, line_width=1.3)
    textbox(s, title, x + 0.2, 2.15, 3.4, 0.35, size=15, color=accent, bold=True)
    metric(s, x + 0.2, 2.65, 3.4, value, label, accent)
    bullets(s, lines, x + 0.22, 3.85, 3.35, 2.1, size=12.5, gap=10)
hslide(
    "Economy · social · prestige",
    "Time is currency, status and a clock.",
    5,
    '<div class="grid3">'
    + "".join(
        f'<div class="card {"gold" if a == GOLD else "purple" if a == PURPLE else ""}">'
        f'<div class="metric {"gold" if a == GOLD else "purple" if a == PURPLE else ""}">{h(v)}</div>'
        f'<div class="metric-label">{h(l)}</div>{hbullets(bs)}</div>'
        for _, _, v, l, a, bs in info
    )
    + "</div>",
)

# Slide 6 — fair play pipeline
s = new()
header(s, "Fair play pipeline", "Untrusted input in. Authoritative state out.", 6)
steps = [
    ("CLIENT", "request only"),
    ("VALIDATE", "player + target"),
    ("RATE LIMIT", "per action"),
    ("COMPUTE", "server values"),
    ("LOCK", "claims + deaths"),
    ("REPLICATE", "view state"),
]
for i, (label, sub) in enumerate(steps):
    x = 0.55 + i * 2.1
    node(s, x, 2.05, 1.78, 1.05, label, sub, CYAN if i % 2 == 0 else GOLD, size=12.5)
    if i < len(steps) - 1:
        arrow(s, x + 1.82, 2.48, 0.22, 0.16, GOLD)
fair_bullets = [
    "Every TS_ remote is untrusted input.",
    "Validate player, target, zone, distance and cooldown.",
    "Rate limits log abuse per player and action.",
    "Rewards are computed server-side, never echoed.",
    "Death, claims and purchases use processing locks.",
]
bullets(s, fair_bullets, 0.75, 3.8, 11.8, 2.55, size=16, gap=12)
shape(s, MSO_SHAPE.ROUNDED_RECTANGLE, 9.85, 6.35, 2.75, 0.5, fill=PANEL2, line=RED, line_width=1.2)
textbox(s, "NO AUTHORITATIVE LOCALLOGIC", 10.0, 6.48, 2.45, 0.26, size=9.5, color=WHITE, bold=True, align=PP_ALIGN.CENTER)
hslide(
    "Fair play pipeline",
    "Untrusted input in. Authoritative state out.",
    6,
    '<div class="pipeline">'
    + "".join(
        f'<div class="step"><b>{h(a)}</b><span>{h(b)}</span></div>'
        + ('<div class="arw">→</div>' if i < len(steps) - 1 else "")
        for i, (a, b) in enumerate(steps)
    )
    + "</div>"
    + hbullets(fair_bullets),
)

# Slide 7 — architecture
s = new()
header(s, "Studio architecture", "One context. Named services. Dedicated remotes.", 7)
tree_lines = [
    ("ReplicatedStorage / TimeSanctuary", "t1"),
    ("  Config · RemotesFolder · Validation", "t2"),
    ("  ProfileSchema · SharedLoader", "t2"),
    ("ServerScriptService / TimeSanctuary", "t1"),
    ("  init.server · 36 services", "t2"),
    ("  world / WorldBuilder", "t3"),
    ("StarterPlayerScripts / TimeSanctuary", "t1"),
    ("  init.client · ui / view only", "t2"),
]
shape(s, MSO_SHAPE.ROUNDED_RECTANGLE, 0.7, 1.95, 5.15, 3.35, fill=PANEL, line=c("334155"), line_width=1)
for i, (txt, cls) in enumerate(tree_lines):
    textbox(s, txt, 0.95, 2.15 + i * 0.34, 4.7, 0.3, size=11.5, color=CYAN if cls == "t1" else TEXT if cls == "t2" else MUTED, bold=(cls == "t1"), font="Consolas")
arch_boxes = [
    (6.35, 2.05, "BOOTSTRAP", CYAN),
    (6.35, 2.95, "ctx.Services", GOLD),
    (6.35, 3.85, "GAMEPLAY SERVICES", CYAN),
    (6.35, 4.75, "DATASTORE + REMOTES", PURPLE),
]
for x, y, label, accent in arch_boxes:
    shape(s, MSO_SHAPE.ROUNDED_RECTANGLE, x, y, 5.95, 0.62, fill=PANEL2, line=accent, line_width=1.2)
    textbox(s, label, x + 0.1, y + 0.17, 5.75, 0.3, size=12, color=WHITE, bold=True, align=PP_ALIGN.CENTER)
    if y < 4.7:
        textbox(s, "▼", x + 2.75, y + 0.62, 0.45, 0.28, size=12, color=GOLD, align=PP_ALIGN.CENTER)
arch_bullets = [
    "One bootstrap builds a shared context for services.",
    "Service keys match module filenames exactly.",
    "RemotesFolder owns every dedicated TS_ channel.",
    "Config modules hold all balance numbers.",
    "LocalScripts only request and render state.",
]
bullets(s, arch_bullets, 0.75, 5.55, 11.8, 1.35, size=12.5, gap=6)
hslide(
    "Studio architecture",
    "One context. Named services. Dedicated remotes.",
    7,
    '<div class="grid3" style="grid-template-columns:1.05fr .95fr">'
    '<div class="tree">'
    + "<br>".join(f'<span class="{cls}">{h(t)}</span>' for t, cls in tree_lines)
    + "</div>"
    '<div class="arch">'
    + '<div class="abox">BOOTSTRAP</div><div class="down">▼</div><div class="abox">ctx.Services</div>'
      '<div class="down">▼</div><div class="abox">GAMEPLAY SERVICES</div><div class="down">▼</div>'
      '<div class="abox">DATASTORE + REMOTES</div>'
    + "</div></div>"
    + hbullets(arch_bullets),
)

# Slide 8 — retention timeline
s = new()
header(s, "Retention timeline", "Short loops first; long goals second.", 8)
shape(s, MSO_SHAPE.RECTANGLE, 0.75, 3.62, 11.85, 0.045, fill=CYAN)
points = [
    (1.0, "0 MIN", "Learn travel, steal, bank", False),
    (3.45, "10 MIN", "First long-session payout", True),
    (5.9, "30 MIN", "Crate pity and zone chase", False),
    (8.35, "DAY 1", "Streak and quest reset", True),
    (10.8, "DAY 7", "Title, badge, prestige", False),
]
for x, when, what, below in points:
    shape(s, MSO_SHAPE.OVAL, x + 0.55, 3.5, 0.3, 0.3, fill=GOLD)
    y = 4.05 if below else 2.15
    textbox(s, when, x, y, 1.4, 0.28, size=12, color=GOLD, bold=True, align=PP_ALIGN.CENTER)
    textbox(s, what, x - 0.1, y + 0.36, 1.6, 0.8, size=12, color=TEXT, align=PP_ALIGN.CENTER)
textbox(s, "Habit loop: risk → reward → bank → upgrade → repeat", 0.8, 6.35, 11.7, 0.35, size=14, color=CYAN, bold=True, align=PP_ALIGN.CENTER)
hslide(
    "Retention timeline",
    "Short loops first; long goals second.",
    8,
    '<div class="timeline"><div class="rail"></div>'
    + "".join(
        f'<div class="tpoint {"below" if b else ""}" style="left:{i*20+1}%">'
        f'<div class="when">{h(w)}</div><div class="dot"></div><div class="what">{h(t)}</div></div>'
        for i, (_, w, t, b) in enumerate(points)
    )
    + "</div>"
    + '<p style="text-align:center;color:#06B6D4;font-weight:800;font-size:14px;margin-top:18px">Habit loop: risk → reward → bank → upgrade → repeat</p>',
)

# Slide 9 — flywheels
s = new()
header(s, "Virality + daily flywheels", "Watchable moments feed growth; streaks feed return.", 9)
loops = [
    (0.7, "VIRAL FLYWHEEL", CYAN, ["CLIP", "DUEL", "GANG", "RIVAL"]),
    (6.85, "DAILY FLYWHEEL", GOLD, ["LOGIN", "QUEST", "STREAK", "EVENT"]),
]
for x, title, accent, labels in loops:
    shape(s, MSO_SHAPE.OVAL, x + 0.7, 2.05, 4.4, 3.15, fill=None, line=accent, line_width=2)
    textbox(s, title, x + 1.25, 3.35, 3.3, 0.4, size=14, color=accent, bold=True, align=PP_ALIGN.CENTER)
    positions = [(x + 1.65, 2.2), (x + 3.75, 2.95), (x + 2.65, 4.35), (x + 0.75, 3.2)]
    for (px, py), label in zip(positions, labels):
        shape(s, MSO_SHAPE.ROUNDED_RECTANGLE, px, py, 1.1, 0.42, fill=PANEL2, line=accent, line_width=1)
        textbox(s, label, px, py + 0.1, 1.1, 0.25, size=10, color=WHITE, bold=True, align=PP_ALIGN.CENTER)
fly_bullets = [
    "Clips travel when kills show huge time swings.",
    "Gangs turn solo heists into social content.",
    "Leaderboards create public rivals and rematches.",
    "Daily streaks make return visits habit-forming.",
    "Events refresh the same map with new stakes.",
]
bullets(s, fly_bullets, 0.75, 5.5, 11.8, 1.4, size=13, gap=6)
hslide(
    "Virality + daily flywheels",
    "Watchable moments feed growth; streaks feed return.",
    9,
    '<div class="loops">'
    + '<div class="loop"><div class="center">VIRAL</div>'
      '<div class="chip" style="top:24px;left:42%">CLIP</div><div class="chip" style="top:42%;right:8px">DUEL</div>'
      '<div class="chip" style="bottom:24px;left:38%">GANG</div><div class="chip" style="top:42%;left:8px">RIVAL</div></div>'
    + '<div class="loop goldloop"><div class="center">DAILY</div>'
      '<div class="chip" style="top:24px;left:40%">LOGIN</div><div class="chip" style="top:42%;right:8px">QUEST</div>'
      '<div class="chip" style="bottom:24px;left:36%">STREAK</div><div class="chip" style="top:42%;left:8px">EVENT</div></div>'
    + "</div>"
    + hbullets(fly_bullets),
)

# Slide 10 — ethical monetization
s = new()
header(s, "Ethical monetization", "Fund the game without selling the win.", 10)
chart_data = ChartData()
chart_data.categories = ["Free / earned time", "Time packs", "Game passes", "Events / crates"]
chart_data.add_series("Target mix", (70, 15, 10, 5))
chart = s.shapes.add_chart(XL_CHART_TYPE.PIE, Inches(0.7), Inches(1.95), Inches(5.6), Inches(4.35), chart_data).chart
chart.has_title = False
chart.has_legend = True
chart.legend.position = XL_LEGEND_POSITION.RIGHT
chart.legend.include_in_layout = False
chart.legend.font.size = Pt(10)
chart.legend.font.color.rgb = TEXT
plot = chart.plots[0]
plot.has_data_labels = True
plot.data_labels.show_percentage = True
plot.data_labels.show_category_name = False
plot.data_labels.show_value = False
plot.data_labels.font.size = Pt(10)
plot.data_labels.font.color.rgb = BG
for point, color in zip(chart.series[0].points, [CYAN, GOLD, PURPLE, GREEN]):
    point.format.fill.solid()
    point.format.fill.fore_color.rgb = color
textbox(s, "Illustrative target mix — not live revenue data", 0.75, 6.45, 5.5, 0.25, size=9.5, color=MUTED)
mon_bullets = [
    "Target mix keeps free progression central.",
    "Time packs fund servers without gating skill.",
    "Passes should stay cosmetic; review stat perks.",
    "All product IDs are zero until publication.",
    "No receipt is granted without MarketplaceService.",
]
bullets(s, mon_bullets, 6.65, 2.1, 5.8, 3.6, size=15, gap=12)
shape(s, MSO_SHAPE.ROUNDED_RECTANGLE, 6.75, 5.9, 5.5, 0.75, fill=PANEL, line=GOLD, line_width=1.3)
textbox(s, "CURRENT STATE: prompts blocked · receipts gated · group sword only", 6.95, 6.1, 5.1, 0.35, size=11, color=WHITE, bold=True, align=PP_ALIGN.CENTER)
hslide(
    "Ethical monetization",
    "Fund the game without selling the win.",
    10,
    '<div class="grid3" style="grid-template-columns:1fr 1fr;align-items:center">'
    '<div><div class="pie"></div><p style="font-size:10px;color:#94A3B8;text-align:center">Illustrative target mix — not live revenue data</p></div>'
    '<div>' + hbullets(mon_bullets) +
    '<div class="card gold" style="min-height:0;margin-top:18px;padding:12px;font-size:11px">'
    'CURRENT STATE: prompts blocked · receipts gated · group sword only</div></div></div>',
)

# ---------------------------------------------------------------------------
# Write outputs
# ---------------------------------------------------------------------------

PPTX_OUT.parent.mkdir(parents=True, exist_ok=True)
prs.save(PPTX_OUT)

doc = f"""<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Steal Time — Anatomy of a Viral Roblox PvP Game</title>
<style>{CSS}</style>
</head>
<body>
<div class="deck">{''.join(html_slides)}</div>
<div class="controls"><button id="prev">← Prev</button><button id="next">Next →</button></div>
<script>{JS}</script>
</body>
</html>
"""
HTML_OUT.write_text(doc, encoding="utf-8")

print(f"Wrote {PPTX_OUT.relative_to(ROOT)}")
print(f"Wrote {HTML_OUT.relative_to(ROOT)}")
