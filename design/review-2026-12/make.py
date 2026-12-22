#!/usr/bin/env python3
"""見直し（2026-12）：iPhone の GO 画面 3 案（正常・異常）と、ストア画像のセーフエリアの確認図。
使い方: python3 make.py <出力フォルダ>。SVG を書き出す（PNG は shot.cjs で Chromium が撮る）。中身は架空。"""
import base64, os, sys

GROUND, FACE, KEY, LINE = '#14161A', '#1D2025', '#2A2E35', '#3A3F47'
TEXT, SUB, FAINT = '#F1EFEA', '#A3A8B0', '#868C95'
WARN, STOP = '#F2B33D', '#EF5B5B'
WARN_BG, STOP_BG = '#33290F', '#3A1A1C'
F = "'Noto Sans CJK JP','Noto Sans JP',sans-serif"
W, H = 393, 852
SCENES = ['客入れ BGM', '開演ベル', 'M1 夜明けの駅', 'SE 雨', 'M2 帰り道', '暗転', 'M3 灯台', 'カーテンコール']


def t(x, y, s, size=15, fill=TEXT, w=400, a='start', ls=0):
    s = s.replace('&', '&amp;').replace('<', '&lt;')
    return (f'<text x="{x}" y="{y}" font-family="{F}" font-size="{size}" font-weight="{w}" fill="{fill}" '
            f'text-anchor="{a}" letter-spacing="{ls}" style="font-feature-settings:\'tnum\'">{s}</text>')


def r(x, y, w, h, rx=0, fill=FACE, stroke='none', sw=1):
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>'


def ln(x1, y1, x2, y2, c=LINE, sw=1, dash=''):
    d = f' stroke-dasharray="{dash}"' if dash else ''
    return f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="{c}" stroke-width="{sw}"{d}/>'


def clock():
    return t(52, 36, '19:42', 16, TEXT, 600, 'middle') + r(W - 58, 24, 25, 12, 3.5, 'none', SUB) + r(W - 56, 26, 18, 8, 2, SUB)


def tabs(on='GO'):
    s = ln(0, 772, W, 772, LINE)
    for i, n in enumerate(['GO', 'セッション', 'ミキサー', 'キー', '設定']):
        x = W / 10 + i * W / 5
        s += t(x, 806, n, 13, TEXT if n == on else SUB, 700 if n == on else 400, 'middle')
        if n == on: s += r(x - 14, 771, 28, 3, 1.5, TEXT)
    return s + r(W / 2 - 67, 838, 134, 5, 2.5, '#5a5f67')


def x_mark(x, y, c): return f'<path d="M{x-4} {y-4} l8 8 M{x+4} {y-4} l-8 8" stroke="{c}" stroke-width="2.4" stroke-linecap="round"/>'
def ok_mark(x, y, c=TEXT): return f'<path d="M{x-5} {y} l3.5 4 l6.5 -8" stroke="{c}" stroke-width="2.2" fill="none" stroke-linecap="round" stroke-linejoin="round"/>'


def macs(y, bad, stop='全ノートオフ'):
    """2台の Mac はいつも両方出す。正常なら無色、異常な側だけ色と×。"""
    s = ''
    for i, name in enumerate(['メイン', 'バックアップ']):
        x = 20 + (0 if i == 0 else 88)
        b = bad and i == 1
        s += (x_mark(x + 5, y - 5, WARN) if b else ok_mark(x + 5, y - 5)) + t(x + 17, y, name, 14, WARN if b else TEXT, 600)
    s += r(W - 128, y - 28, 108, 44, 10, STOP_BG, STOP, 1.2) + t(W - 74, y - 0.5, stop, 14, STOP, 700, 'middle')
    return s


def go(x, y, w, h, bad, size=60, sub='4  SE 雨'):
    return (r(x, y, w, h, 18, KEY, '#59606A', 1.5) + t(x + w / 2, y + h / 2 + size * .16, 'GO', size, TEXT, 800, 'middle', 1)
            + t(x + w / 2, y + h - 22, sub + (' を、メインだけで再生' if bad else ' を再生'), 15, WARN if bad else SUB, 600, 'middle'))


def small_keys(y):
    s = ''
    for i, n in enumerate(['前へ', '次へ', '停止（長押し）']):
        w = [92, 92, 153][i]; x = [20, 120, 220][i]
        s += r(x, y, w, 48, 12, FACE, LINE) + t(x + w / 2, y + 30, n, 15, TEXT, 600, 'middle')
    return s


def plan1(bad):
    """進行表：画面＝台本。いま鳴っている行が開き、次の行がそのまま GO につながる。"""
    s = clock() + macs(92, bad) + ln(0, 118, W, 118)
    y = 146
    for i in (0, 1):
        s += t(28, y, str(i + 1), 15, FAINT, 500, 'middle') + t(52, y, SCENES[i], 16, FAINT)
        y += 34
    y -= 12
    s += r(0, y, W, 118, 0, FACE) + t(28, y + 38, '3', 20, TEXT, 700, 'middle') + t(52, y + 38, SCENES[2], 24, TEXT, 700)
    s += t(W - 20, y + 40, '0:26', 34, TEXT, 700, 'end', -1)
    s += r(52, y + 60, W - 72, 6, 3, LINE) + r(52, y + 60, (W - 72) * .8, 6, 3, TEXT)
    s += t(52, y + 94, 'バックアップは応答なし（12 秒前から）' if bad else '2台とも再生中', 14, WARN if bad else SUB, 600 if bad else 400)
    y += 118
    s += t(28, y + 40, '4', 20, TEXT, 700, 'middle') + t(52, y + 40, SCENES[3], 22, TEXT, 600) + t(W - 20, y + 39, '次', 15, SUB, 600, 'end')
    s += ln(20, y + 62, W - 20, y + 62)
    y += 92
    for i in (4, 5, 6):
        s += t(28, y, str(i + 1), 15, SUB, 500, 'middle') + t(52, y, SCENES[i], 16, SUB)
        y += 34
    s += go(20, 530, W - 40, 166, bad) + small_keys(710)
    return s + tabs()


def plan2(bad):
    """2本の線：メインとバックアップの線が並んで進む。そろっていれば横棒でつながり、切れた所で途切れる。"""
    s = clock() + macs(92, bad)
    xm, xb = 44, 92
    top, now, nxt, end = 128, 262, 392, 506
    c = WARN if bad else TEXT
    s += ln(xm, top, xm, now, TEXT, 5) + ln(xm, now, xm, end, LINE, 5)
    if bad:
        s += ln(xb, top, xb, now - 44, TEXT, 5) + ln(xb, now - 24, xb, end, WARN, 3, '2 9') + x_mark(xb, now - 34, WARN)
    else:
        s += ln(xb, top, xb, now, TEXT, 5) + ln(xb, now, xb, end, LINE, 5)
    for yy, n, state in [(160, 1, 'past'), (now, 2, 'now'), (nxt, 3, 'next'), (470, 4, 'later')]:
        fill = {'past': FAINT, 'now': TEXT, 'next': TEXT, 'later': SUB}[state]
        dead = bad and state != 'past'
        big = state == 'now'
        if big and not dead: s += ln(xm, yy, xb, yy, TEXT, 5)
        s += f'<circle cx="{xm}" cy="{yy}" r="{11 if big else 7}" fill="{TEXT if state in ("past","now") else GROUND}" stroke="{TEXT if state!="later" else SUB}" stroke-width="3"/>'
        if not dead:
            s += f'<circle cx="{xb}" cy="{yy}" r="{11 if big else 7}" fill="{TEXT if state in ("past","now") else GROUND}" stroke="{TEXT if state!="later" else SUB}" stroke-width="3"/>'
        s += t(126, yy + (2 if big else 6), f'{n+1}  {SCENES[n]}', {'now': 26, 'next': 21}.get(state, 16), fill, 700 if big else 600 if state == 'next' else 400)
        if big:
            s += t(126, yy + 48, '残り 0:26', 26, TEXT, 700, ls=-.5)
            if bad: s += t(126, yy + 74, 'バックアップが止まっています', 14, WARN, 600)
        if state == 'next': s += t(126, yy + 30, '次に鳴らす', 14, SUB)
    s += go(20, 530, W - 40, 166, bad) + small_keys(710)
    return s + tabs()


def plan3(bad):
    """残り時間：画面の明るい面が水位のように減る。0 に近づいたら GO の用意。"""
    s = r(0, 118, W, 380, 0, FACE) + r(0, 118 + 76, W, 304, 0, '#2C3138')
    s = clock() + s + r(0, 0, W, 118, 0, GROUND) + clock() + macs(92, bad)
    s += t(20, 160, '3  M1 夜明けの駅', 22, TEXT, 700)
    s += t(W / 2, 334, '0:26', 128, TEXT, 700, 'middle', -5)
    s += t(W / 2, 376, '残り', 16, SUB, 600, 'middle')
    if bad:
        s += r(20, 416, W - 40, 58, 12, WARN_BG, WARN, 1.2) + x_mark(42, 445, WARN) + t(60, 441, 'バックアップが応答なし', 15, WARN, 700) + t(60, 462, 'メインは再生中。GO はメインだけに届きます', 13, TEXT)
    s += go(20, 516, W - 40, 180, bad) + small_keys(710)
    return s + tabs()


def phone(x, y, inner, cap, note, k):
    return (f'<g transform="translate({x},{y})">' + t(0, -52, cap, 24, '#16181B', 800) + t(0, -24, note, 15, '#50555C')
            + r(-9, -9, W + 18, H + 18, 58, '#24272c')
            + f'<clipPath id="k{k}"><rect width="{W}" height="{H}" rx="50"/></clipPath><g clip-path="url(#k{k})">{r(0,0,W,H,0,GROUND)}{inner}</g>'
            + r(W / 2 - 61, 14, 122, 34, 17, '#000') + '</g>')


def sheet(title, lead, f, n1, n2):
    w, h = 960, 1130
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{r(0,0,w,h,0,"#E9E7E2")}'
            + t(50, 66, title, 34, '#16181B', 800) + t(50, 102, lead, 17, '#3A3E44')
            + phone(50, 224, f(False), '正常なとき', n1, 'a') + phone(515, 224, f(True), 'バックアップが止まったとき', n2, 'b') + '</svg>')


def safe(img, w, h, box, title, note):
    with open(img, 'rb') as fh: b = base64.b64encode(fh.read()).decode()
    k = 1000 / w; hh = h * k; x, y, bw, bh = [v * k for v in box]
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="1080" height="{hh+170:.0f}" viewBox="0 0 1080 {hh+170:.0f}">{r(0,0,1080,hh+170,0,"#E9E7E2")}'
            + t(40, 56, title, 28, '#16181B', 800) + t(40, 90, note, 16, '#3A3E44')
            + f'<image x="40" y="120" width="1000" height="{hh}" href="data:image/png;base64,{b}"/>'
            + f'<path fill="{STOP}" fill-opacity=".34" fill-rule="evenodd" d="M40 120h1000v{hh}h-1000z M{40+x} {120+y}h{bw}v{bh}h-{bw}z"/>'
            + r(40 + x, 120 + y, bw, bh, 0, 'none', '#fff', 3) + '</svg>')


if __name__ == '__main__':
    out = sys.argv[1]; os.makedirs(out, exist_ok=True)
    root = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', 'deliverables', 'appstore-creative'))
    files = {
        'go-1-script': sheet('案1　進行表', '主役は「次の行」。画面そのものが台本で、上から下へ進みます。', plan1, '色なし。いまの行だけ開く', '止まった側と、GO の届く先に黄色'),
        'go-2-lines': sheet('案2　2本の線', '主役は「並んで進む2台」。そろっていれば横棒でつながります。', plan2, '2本がそろって進む', '切れた場所で線が途切れる'),
        'go-3-time': sheet('案3　残り時間', '主役は「あと何秒」。明るい面が水位のように減っていきます。', plan3, '離れた所からも読める', '止まった理由と影響を1か所に'),
        'store-header-safe': safe(f'{root}/header-poster-ja-3840x1646.png', 3840, 1646, (1097, 493, 1646, 661), '今のヘッダー：見出しが安全な範囲の外', '白い枠の外（赤い所）は、機種や向きで切れることがあります（Apple の仕様の数字）'),
        'store-search-safe': safe(f'{root}/search-results-ja-3840x2560.png', 3840, 2560, (836, 765, 2168, 1030), '今の検索結果の画像：見出しも iPhone も範囲の外', '白い枠の外（赤い所）は、機種や向きで切れることがあります（Apple の仕様の数字）'),
    }
    for n, s in files.items(): open(f'{out}/{n}.svg', 'w', encoding='utf-8').write(s)
