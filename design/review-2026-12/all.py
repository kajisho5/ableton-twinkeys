#!/usr/bin/env python3
"""見直し（2026-12）：全端末の画面（進行表の考え方）。python3 all.py <出力フォルダ> で SVG を書き、shot.cjs で PNG にする。"""
import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make import t, r, ln, x_mark, ok_mark, SCENES, GROUND, FACE, KEY, LINE, TEXT, SUB, FAINT, WARN, STOP, WARN_BG, STOP_BG

PAPER, INK, INK2 = '#E9E7E2', '#16181B', '#50555C'
TR = ['Music', 'SE', 'Amb', 'Click', 'Pad', 'FX']
CLIPS = [['客入れ', '', '夜明けの駅', '', '帰り道', '', '灯台', 'カーテンコール'], ['', '開演ベル', '', '雨', '', '扉', '', '拍手'],
         ['ロビー', '', '駅', '夜の街', '', '', '波', ''], ['', '', 'クリック', '', 'クリック', '', 'クリック', ''],
         ['', '', 'パッド', '', 'パッド', '', 'パッド', ''], ['', '', '', '雷', '', '', '汽笛', '']]
TC = ['#C9705F', '#C99A52', '#6FA36F', '#6590BF', '#9180BE', '#BB7599']   # トラックの色（Live で付けた色。見分けるための細い印だけに使う）
_k = [0]


def g(x, y, s, sc=1): return f'<g transform="translate({x},{y}) scale({sc})">{s}</g>'
def clip(w, h, rx, s):
    _k[0] += 1
    return f'<clipPath id="q{_k[0]}"><rect width="{w}" height="{h}" rx="{rx}"/></clipPath><g clip-path="url(#q{_k[0]})">{s}</g>'
def fit(n, w, size):
    # 入りきらない名前は「…」で切る（全角 = 1 文字分、半角 = 0.56）
    use = 0; out = ''
    for ch in n:
        use += size * (.56 if ord(ch) < 256 else 1)
        if use > w: return out[:-1] + '…'
        out += ch
    return n
def lock(x, y, on=False, c=SUB):
    d = 'M-5 -1 v-4 a5 5 0 0 1 10 0 v4' if on else 'M-5 -1 v-4 a5 5 0 0 1 9.6 -1.8'
    return f'<g transform="translate({x},{y})"><path d="{d}" fill="none" stroke="{c}" stroke-width="2"/><rect x="-7.5" y="-1" width="15" height="11" rx="2.5" fill="{c}"/></g>'
def play(x, y, c=TEXT, k=1): return f'<path d="M{x-5*k} {y-7*k} L{x+8*k} {y} L{x-5*k} {y+7*k} Z" fill="{c}"/>'
def sq(x, y, c=TEXT, k=1): return r(x - 6 * k, y - 6 * k, 12 * k, 12 * k, 1.5, c)
def btn(x, y, w, h, s, size=15, fill=FACE, st=LINE, c=TEXT, rx=12, wt=600): return r(x, y, w, h, rx, fill, st, 1.2) + t(x + w / 2, y + h / 2 + size * .36, s, size, c, wt, 'middle')
def stopb(x, y, w, h, s='全ノートオフ', size=14): return btn(x, y, w, h, s, size, STOP_BG, STOP, STOP, 10, 700)
def goal(x, y, w, h, name, bad, size=60, sub=15):
    return (r(x, y, w, h, 18, KEY, '#59606A', 1.5) + t(x + w / 2, y + h / 2 + size * .16, 'GO', size, TEXT, 800, 'middle', 1)
            + t(x + w / 2, y + h - sub * 1.5, name + (' を、メインだけで再生' if bad else ' を再生'), sub, WARN if bad else SUB, 600, 'middle'))
def state(x, y, bad, size=14, gap=88):
    s = ''
    for i, n in enumerate(['メイン', 'バックアップ']):
        b = bad and i == 1; X = x + i * gap
        s += (x_mark(X + 5, y - 5, WARN) if b else ok_mark(X + 5, y - 5)) + t(X + 17, y, n, size, WARN if b else TEXT, 600)
    return s


# ---------------- iPhone 縦 393x852 ----------------
W, H = 393, 852
def chrome(bad=False, on='GO', stop='全ノートオフ', names=('GO', 'セッション', 'ミキサー', 'キー', '設定')):
    s = t(52, 36, '19:42', 16, TEXT, 600, 'middle') + r(W - 58, 24, 25, 12, 3.5, 'none', SUB) + r(W - 56, 26, 18, 8, 2, SUB)
    s += state(16, 92, bad, 14, 76) + r(208, 64, 44, 44, 10, FACE, LINE) + lock(230, 84) + stopb(260, 64, 117, 44, stop) + ln(0, 118, W, 118)
    s += r(0, 772, W, 80, 0, GROUND) + ln(0, 772, W, 772)
    for i, n in enumerate(names):
        x = W / len(names) * (i + .5)
        s += t(x, 806, n, 13, TEXT if n == on else SUB, 700 if n == on else 400, 'middle')
        if n == on: s += r(x - 14, 771, 28, 3, 1.5, TEXT)
    return s + r(W / 2 - 67, 838, 134, 5, 2.5, '#5a5f67')

def nowrow(x, y, w, n, name, left, frac, note, notec=SUB, h=118, size=24):
    return (r(x, y, w, h, 0, FACE) + t(x + 28, y + 38, n, size * .8, TEXT, 700, 'middle') + t(x + 52, y + 38, name, size, TEXT, 700)
            + t(x + w - 20, y + 40, left, size * 1.4, TEXT, 700, 'end', -1) + r(x + 52, y + 60, w - 72, 6, 3, LINE)
            + r(x + 52, y + 60, (w - 72) * frac, 6, 3, TEXT) + t(x + 52, y + 94, note, 14, notec, 600 if notec != SUB else 400))

def ip_go(bad=False):
    y = 146; s = ''
    for i in (0, 1): s += t(28, y, str(i + 1), 15, FAINT, 500, 'middle') + t(52, y, SCENES[i], 16, FAINT); y += 34
    y -= 12
    s += nowrow(0, y, W, '3', SCENES[2], '0:26', .8, 'バックアップは応答なし（12 秒前から）' if bad else '2台とも再生中', WARN if bad else SUB)
    s += '' if bad else t(W - 20, y + 94, '124.00 BPM　17.3.1', 14, SUB, 400, 'end')
    y += 118
    s += t(28, y + 40, '4', 20, TEXT, 700, 'middle') + t(52, y + 40, SCENES[3], 22, TEXT, 600) + t(W - 20, y + 39, '次', 15, SUB, 600, 'end') + ln(20, y + 62, W - 20, y + 62)
    y += 92
    for i in (4, 5, 6): s += t(28, y, str(i + 1), 15, SUB, 500, 'middle') + t(52, y, SCENES[i], 16, SUB); y += 34
    s += goal(20, 530, W - 40, 166, '4  SE 雨', bad)
    for x, w, n in ((20, 92, '前へ'), (120, 92, '次へ'), (220, 153, '停止（長押し）')): s += btn(x, 710, w, 48, n)
    return s + chrome(bad)

def ip_session():
    s = r(20, 130, 250, 44, 10, FACE, LINE) + t(36, 158, '番号か名前で探す', 15, SUB) + btn(280, 130, 93, 44, '追従中', 15, KEY)
    y = 186
    for i in range(6):
        now, nx = i == 2, i == 3; h = 246 if now else 52
        if now: s += r(0, y, W, h, 0, FACE)
        c = FAINT if i < 2 else TEXT
        s += t(28, y + 33, str(i + 1), 16, c, 700 if now or nx else 500, 'middle') + t(52, y + 33, SCENES[i], 20 if now else 17, c, 700 if now else 600 if nx else 400)
        if now: s += t(W - 76, y + 34, '0:26', 22, TEXT, 700, 'end')
        elif nx: s += t(W - 76, y + 33, '次', 15, SUB, 600, 'end')
        s += r(W - 64, y + 4, 44, 44, 10, KEY if now else GROUND, LINE) + play(W - 42, y + 26, c)
        if now:
            j = 0
            for k in range(6):
                n = CLIPS[k][2]; X = 20 + (j % 2) * 180; Y = y + 58 + (j // 2) * 60; j += 1
                s += r(X, Y, 173, 52, 8, KEY if n else GROUND, LINE) + r(X + 10, Y + 12, 4, 28, 2, TC[k]) + t(X + 24, Y + 21, TR[k], 12, SUB) + t(X + 24, Y + 41, n or 'なし', 15, TEXT if n else FAINT, 600)
                if n: s += sq(X + 153, Y + 26, TEXT, .8)
        y += h
        if not now: s += ln(20, y, W - 20, y, '#262A30')
    s += r(0, 700, W, 72, 0, GROUND) + ln(0, 700, W, 700)
    s += r(20, 712, 60, 48, 12, KEY, LINE) + play(50, 736) + btn(88, 712, 172, 48, '全クリップ停止（長押し）', 13) + t(W - 20, 732, '124.00 BPM', 15, TEXT, 600, 'end') + t(W - 20, 754, '17.3.1', 14, SUB, 400, 'end')
    return s + chrome(on='セッション')

def strip(x, y, w, h, name, db, pos, lev, col, mute=False, master=False):
    top, bot = y + 40, y + h - 112; L = bot - top
    s = r(x, y, w, h, 10, FACE) + t(x + w / 2, y + 26, db, 15, TEXT, 700, 'middle')
    z = top + L * .16
    s += ln(x + 8, z, x + w - 8, z, SUB, 1, '3 3') + r(x + w * .36 - 2, top, 4, L, 2, '#0D0F12')
    s += r(x + w - 17, top, 8, L, 2, '#0D0F12') + (r(x + w - 17, bot - L * lev, 8, L * lev, 2, SUB) if lev and not mute else '')
    c = top + L * pos
    s += r(x + 7, c - 14, w * .72 - 14, 28, 5, '#4A505A', '#6A717B') + ln(x + 12, c, x + w * .72 - 12, c, TEXT, 2)
    if not master:
        k = (w - 14) / 2
        for i, n in enumerate('MS'):
            on = mute and n == 'M'
            s += r(x + 5 + i * (k + 4), bot + 12, k, 44, 8, WARN_BG if on else GROUND, WARN if on else LINE) + t(x + 5 + i * (k + 4) + k / 2, bot + 39, n, 15, WARN if on else TEXT, 700, 'middle')
    s += r(x + 8, y + h - 34, w - 16, 3, 1.5, col) + t(x + w / 2, y + h - 12, name, 13, TEXT, 600, 'middle')
    return s
DB = ['-2.8', '-6.0', '-10.0', '-∞', '-7.6', '-14.0']; PO = [.27, .37, .48, .96, .42, .57]; LV = [.62, 0, .3, 0, .5, 0]

def ip_mixer():
    s = r(20, 130, W - 40, 44, 10, FACE, LINE)
    for i, n in enumerate(['音量', 'パン', 'センド A', 'センド B']):
        w = (W - 40) / 4; X = 20 + i * w
        if i == 0: s += r(X + 3, 133, w - 6, 38, 8, KEY)
        s += t(X + w / 2, 157, n, 14, TEXT if i == 0 else SUB, 700 if i == 0 else 400, 'middle')
    b = ''.join(strip(20 + i * 76, 188, 70, 568, TR[i], DB[i], PO[i], LV[i], TC[i], i == 3) for i in range(5))
    s += b + r(290, 180, 103, 584, 0, GROUND) + ln(292, 188, 292, 756) + strip(303, 188, 74, 568, 'マスター', '0.0', .16, .7, SUB, master=True)
    return s + chrome(on='ミキサー')

KEYS = [('↑', '前のシーン'), ('↓', '次のシーン'), ('Space', '再生'), ('Return', '選んだシーン'), ('Esc', '停止'), ('A', 'SE 拍手'), ('B', 'SE 歓声'), ('←', '（メモなし）')]
def ip_keys():
    s = r(0, 118, W, 92, 0, FACE) + t(20, 146, '直前のキュー', 13, SUB) + t(20, 180, '次のシーン', 24, TEXT, 700) + ok_mark(236, 172) + t(250, 178, '2台に届きました', 15, TEXT, 600)
    for i, (k, m) in enumerate(KEYS):
        X, Y = 20 + (i % 2) * 180, 226 + (i // 2) * 106
        s += r(X, Y, 173, 98, 14, KEY if '（' not in m else FACE, LINE) + t(X + 16, Y + 42, m, 19, TEXT if '（' not in m else FAINT, 700) + t(X + 16, Y + 76, k, 16, SUB, 600)
    s += t(20, 680, 'メモは Mac の「設定 → キューのキー」で書けます', 13, SUB)
    return s + chrome(on='キー')

Q = [('11', '鳥の声（朝）'), ('11.5', '夜の環境音（ループ）'), ('12', '雨の音（遠く）'), ('13', '雷鳴 1'), ('14', '雨 フェードアウト'), ('15', '映像へ合図')]
def ip_qlab():
    y = 118
    s = r(0, y, W, 176, 0, FACE) + t(30, y + 38, '12', 19, TEXT, 700, 'middle') + t(58, y + 38, Q[2][1], 24, TEXT, 700) + t(W - 20, y + 40, '1:03', 33, TEXT, 700, 'end', -1)
    s += r(58, y + 60, W - 78, 6, 3, LINE) + r(58, y + 60, (W - 78) * .68, 6, 3, TEXT) + t(58, y + 94, '2台とも再生中', 14, SUB)
    s += ln(58, y + 112, W - 20, y + 112) + t(30, y + 146, '11.5', 14, TEXT, 600, 'middle') + t(58, y + 146, Q[1][1], 16, TEXT, 600) + t(W - 20, y + 146, 'くり返し', 14, SUB, 400, 'end')
    y += 176
    s += t(30, y + 40, '13', 19, TEXT, 700, 'middle') + t(58, y + 40, Q[3][1], 22, TEXT, 600) + t(W - 20, y + 39, '次　0:12', 15, SUB, 600, 'end') + ln(20, y + 62, W - 20, y + 62)
    y += 92
    for n, m in Q[4:] + [('20', '第2場'), ('21', '街のざわめき')]: s += t(30, y, n, 15, SUB, 500, 'middle') + t(58, y, m, 16, SUB); y += 34
    s += goal(20, 530, W - 40, 166, '13  雷鳴 1', False)
    for x, w, n in ((20, 92, '前へ'), (120, 92, '次へ'), (220, 153, '停止（長押し）')): s += btn(x, 710, w, 48, n)
    return s + chrome(stop='PANIC', names=('GO', '一覧', 'キー', '設定'))

def ip_lost(sheet=False):
    s = t(28, 340, '3', 19, SUB, 600, 'middle') + t(52, 340, SCENES[2], 22, SUB, 600) + t(52, 366, 'メインから最後に届いた状態です', 14, TEXT)
    s += ln(20, 392, W - 20, 392) + t(28, 432, '4', 19, SUB, 600, 'middle') + t(52, 432, SCENES[3], 20, SUB, 600) + t(W - 20, 431, '次', 15, SUB, 600, 'end')
    s += r(20, 530, W - 40, 166, 18, FACE, LINE) + t(W / 2, 612, 'GO', 60, FAINT, 800, 'middle', 1) + t(W / 2, 674, 'つながるまで押せません', 15, SUB, 600, 'middle')
    for x, w, n in ((20, 92, '前へ'), (120, 92, '次へ'), (220, 153, '停止（長押し）')): s += btn(x, 710, w, 48, n, c=FAINT)
    s += r(0, 119, W, 176, 0, WARN_BG) + t(20, 156, 'メインの Mac が応答しません', 21, WARN, 700) + t(20, 182, '12 秒前から。バックアップの Mac は見つかっています。', 14, TEXT)
    s += btn(20, 206, W - 40, 68, 'バックアップに切り替える', 20, WARN, WARN, '#1B1500', 14, 800)
    c = chrome().replace(state(16, 92, False, 14, 76), x_mark(21, 87, WARN) + t(33, 92, 'メイン', 14, WARN, 600) + ok_mark(97, 87) + t(109, 92, 'バックアップ', 14, TEXT, 600))
    s += c
    if sheet:
        s += r(0, 0, W, H, 0, '#000000A8') + r(0, 470, W, 420, 28, '#22262B') + r(W / 2 - 18, 482, 36, 5, 2.5, '#5a5f67')
        s += t(24, 536, 'バックアップに切り替えますか？', 22, TEXT, 700) + t(24, 572, 'Backup Stage Mac がメインになります。', 15.5, TEXT)
        s += t(24, 600, 'iPhone もこの Mac につなぎ直します。', 14, SUB)
        s += r(24, 640, W - 48, 92, 16, '#5B4A1E') + clip_at(24, 640, W - 48, 92, 16, .55) + t(W / 2, 694, '1秒長押しで切り替え', 21, TEXT, 800, 'middle') + t(W / 2, 784, 'やめる', 17, TEXT, 600, 'middle')
    return s
def clip_at(x, y, w, h, rx, frac): return g(x, y, clip(w, h, rx, r(0, 0, w * frac, h, 0, '#A87E26')))
def ip_pair():
    s = t(52, 36, '19:42', 16, TEXT, 600, 'middle') + t(24, 120, 'Mac とつなぐ', 30, TEXT, 800) + t(24, 152, 'Mac の TwinKeys と同じ合言葉を入れてください。', 14.5, SUB)
    s += r(24, 176, W - 48, 64, 14, FACE, '#59606A') + t(W / 2, 218, 'K7MQ2-WX9TP', 27, TEXT, 700, 'middle', 1) + t(24, 288, '近くの Mac', 14, SUB)
    for i, (n, d) in enumerate([('Main Stage Mac', 'メイン'), ('Backup Stage Mac', 'バックアップ')]):
        y = 300 + i * 72; s += t(24, y + 32, n, 18, TEXT, 700) + t(24, y + 54, d, 14, SUB) + btn(W - 108, y + 14, 84, 44, '接続', 15, KEY) + ln(24, y + 72, W - 24, y + 72)
    s += t(24, 510, 'Mac がなくても試せます', 14, SUB)
    for i, (n, d) in enumerate([('Live の見本', 'シーンとクリップ'), ('QLab の見本', 'キューの一覧')]): s += r(24 + i * 176, 524, 169, 92, 14, FACE, LINE) + t(42 + i * 176, 564, n, 18, TEXT, 700) + t(42 + i * 176, 590, d, 14, SUB)
    return s + t(24, 646, '架空のデータです。Mac には何も送りません。', 13.5, SUB) + r(W / 2 - 67, 838, 134, 5, 2.5, '#5a5f67')

def phone(x, y, inner, cap, note, w=W, h=H, rx=50, isl=True):
    s = t(0, -48, cap, 22, INK, 800) + t(0, -22, note, 14.5, INK2) + r(-9, -9, w + 18, h + 18, rx + 8, '#24272c') + clip(w, h, rx, r(0, 0, w, h, 0, GROUND) + inner)
    if isl: s += r(w / 2 - 61, 14, 122, 34, 17, '#000') if h > w else r(14, h / 2 - 61, 34, 122, 17, '#000')
    return g(x, y, s)
def page(w, h, title, lead, body):
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{r(0,0,w,h,0,PAPER)}{t(50,66,title,34,INK,800)}{t(50,102,lead,17,"#3A3E44")}{body}</svg>'


# ---------------- iPhone 横 852x393 ----------------
def topland(w, bad=False, x0=62, h=56, stop='全ノートオフ', tempo=True, stops=False):
    s = state(x0, h / 2 + 5, bad, 14, 80) + ln(0, h, w, h)
    if tempo: s += r(x0 + 220, 8, 44, h - 16, 10, KEY, LINE) + play(x0 + 242, h / 2) + (btn(x0 + 270, 6, 116, 44, '停止（長押し）', 12.5, rx=10) + t(x0 + 398, 26, '124.00 BPM', 13, SUB) + t(x0 + 398, 44, '17.3.1', 13, SUB) if stops else t(x0 + 282, h / 2 + 5, '124.00 BPM　17.3.1', 14, SUB))
    s += r(w - 246, 6, 44, 44, 10, FACE, LINE) + lock(w - 224, 26) + stopb(w - 194, 6, 128, 44, stop)
    return s
def rail(on, w=852, h=393):
    s = ln(w - 118, 56, w - 118, h)
    for i, n in enumerate(['GO', 'セッション', 'ミキサー', 'キー', '設定']):
        y = 56 + (h - 66) / 5 * (i + .5)
        s += t(w - 106, y + 5, n, 14, TEXT if n == on else SUB, 700 if n == on else 400)
        if n == on: s += r(w - 119.5, y - 14, 3, 28, 1.5, TEXT)
    return s
def il_go(bad):
    s = t(84, 84, '2', 14, FAINT, 500, 'middle') + t(106, 84, SCENES[1], 15, FAINT)
    s += g(56, 98, nowrow(0, 0, 356, '3', SCENES[2], '0:26', .8, 'バックアップは応答なし（12 秒前から）' if bad else '2台とも再生中', WARN if bad else SUB, 106, 21))
    s += t(84, 238, '4', 18, TEXT, 700, 'middle') + t(106, 238, SCENES[3], 20, TEXT, 600) + t(392, 238, '次', 14, SUB, 600, 'end') + ln(76, 256, 392, 256)
    s += t(84, 284, '5', 14, SUB, 500, 'middle') + t(106, 284, SCENES[4], 15, SUB)
    for x, w, n in ((62, 86, '前へ'), (156, 86, '次へ'), (250, 144, '停止（長押し）')): s += btn(x, 316, w, 48, n)
    return s + goal(424, 72, 298, 292, '4  SE 雨', bad, 84) + topland(852, bad) + rail('GO')
def il_session():
    s = ''; X0 = 56; nw = 184; cw = 80
    for k in range(6): s += r(X0 + nw + 8 + k * cw, 84, 40, 3, 1.5, TC[k]) + t(X0 + nw + 8 + k * cw, 78, TR[k], 13, SUB, 600)
    s += r(X0 + 6, 61, 104, 26, 7, FACE, LINE) + t(X0 + 16, 79, '名前で探す', 12.5, SUB) + r(X0 + 116, 61, 60, 26, 7, KEY, LINE) + t(X0 + 146, 79, '追従中', 12.5, TEXT, 600, 'middle')
    y = 94
    for i in range(1, 7):
        now, nx = i == 2, i == 3
        if now: s += r(X0, y, 678, 50, 0, FACE)
        c = FAINT if i < 2 else TEXT
        s += r(X0 + 6, y + 3, nw - 10, 44, 8, KEY if now else GROUND, LINE) + t(X0 + 26, y + 31, str(i + 1), 15, c, 700, 'middle') + t(X0 + 44, y + 31, SCENES[i], 15.5, c, 700 if now else 600 if nx else 400)
        if nx: s += t(X0 + nw - 14, y + 31, '次', 13, SUB, 600, 'end')
        for k in range(6):
            n = CLIPS[k][i]; X = X0 + nw + 2 + k * cw
            if n: s += r(X, y + 3, cw - 6, 44, 8, KEY if now else FACE, '#59606A' if now else LINE) + t(X + 9, y + (22 if now else 30), fit(n, cw - 22, 13), 13, c, 600) + (t(X + 9, y + 40, '0:26', 13, TEXT, 700) if now else '')
            else: s += sq(X + cw / 2 - 3, y + 25, '#33383F', .55)
        y += 50
    return s + r(0, 0, 852, 56, 0, GROUND) + topland(852, stops=True) + rail('セッション')


# ---------------- iPad 横 1376x1032 ・縦 1032x1376 ----------------
def table(x, y, w, h, bad, rows=8, nw=250):
    cw = (w - nw - 8) / 6
    s = r(x + 14, y + 2, nw - 108, 32, 8, FACE, LINE) + t(x + 28, y + 23, '番号か名前', 14, SUB) + r(x + nw - 88, y + 2, 74, 32, 8, KEY, LINE) + t(x + nw - 51, y + 23, '追従中', 14, TEXT, 600, 'middle') + ''.join(r(x + nw + 6 + k * cw, y + 32, 34, 3, 1.5, TC[k]) + t(x + nw + 6 + k * cw, y + 24, TR[k], 14, SUB, 600) for k in range(6))
    y += 44; rh = (h - 44 - 132) / (rows - 1)
    for i in range(rows):
        now, nx = i == 2, i == 3; H1 = 132 if now else rh; c = FAINT if i < 2 else TEXT
        if now: s += r(x, y, w, H1, 0, FACE)
        m = y + (38 if now else H1 / 2)
        s += t(x + 28, m + 6, str(i + 1), 20 if now else 17, c, 700 if now or nx else 500, 'middle') + t(x + 52, m + 6, SCENES[i], 23 if now else 18, c, 700 if now else 600 if nx else 400)
        if nx: s += t(x + nw - 14, m + 6, '次', 15, SUB, 600, 'end')
        if now:
            s += t(x + 52, y + 88, '0:26', 38, TEXT, 700, ls=-1) + r(x + 52, y + 102, nw - 70, 6, 3, LINE) + r(x + 52, y + 102, (nw - 70) * .8, 6, 3, TEXT)
        ch = 64 if now else min(rh - 12, 56)
        for k in range(6):
            n = CLIPS[k][i]; X = x + nw + k * cw; Y = y + (18 if now else (H1 - ch) / 2)
            if n: s += r(X, Y, cw - 8, ch, 9, KEY if now else FACE, '#59606A' if now else LINE) + t(X + 12, Y + ch / 2 + 5, fit(n, cw - 32, 15), 15, c, 600)
            else: s += sq(X + cw / 2 - 4, Y + ch / 2, '#33383F', .7)
        if now: s += t(x + nw, y + 112, 'バックアップは応答なし（12 秒前から）' if bad else '2台とも再生中', 15, WARN if bad else SUB, 600 if bad else 400)
        y += H1
        if not now and i != 1: s += ln(x + 16, y, x + w - 16, y, '#262A30')
    return s
def mixer(x, y, w, h):
    n = 7; cw = w / n
    return ''.join(strip(x + i * cw, y, cw - 6, h, TR[i], DB[i], PO[i], LV[i], TC[i], i == 3) for i in range(6)) + strip(x + 6 * cw, y, cw - 6, h, 'マスター', '0.0', .16, .7, SUB, master=True)
def keysrow(x, y, w, h):
    cw = w / 8
    return ''.join(r(x + i * cw, y, cw - 8, h, 10, KEY if '（' not in m else FACE, LINE) + t(x + i * cw + 12, y + 28, m.strip('（）'), 13, TEXT if '（' not in m else FAINT, 700) + t(x + i * cw + 12, y + h - 13, k, 13, SUB, 600) for i, (k, m) in enumerate(KEYS))
def padtop(w, bad):
    s = t(28, 24, '19:42', 13, SUB, 600) + r(w - 48, 13, 24, 11, 3, 'none', SUB) + r(w - 46, 15, 17, 7, 1.5, SUB)
    s += state(28, 66, bad, 18, 108) + r(290, 38, 56, 44, 10, KEY, LINE) + play(318, 60) + btn(354, 38, 118, 44, '停止（長押し）', 13, rx=10) + btn(480, 38, 176, 44, '全クリップ停止（長押し）', 13, rx=10) + t(672, 57, '124.00 BPM', 14, SUB) + t(672, 77, '17.3.1', 14, SUB)
    s += r(w - 228, 38, 44, 44, 10, FACE, LINE) + lock(w - 206, 58) + stopb(w - 176, 38, 148, 44, size=16) + ln(0, 94, w, 94)
    return s
def padtabs(w, h, names, on='本番'):
    s = ln(0, h - 58, w, h - 58)
    for i, n in enumerate(names):
        x = w / 2 + (i - (len(names) - 1) / 2) * 130
        s += t(x, h - 24, n, 16, TEXT if n == on else SUB, 700 if n == on else 400, 'middle') + (r(x - 18, h - 59.5, 36, 3, 1.5, TEXT) if n == on else '')
    return s
def pad_l(bad):
    w, h = 1376, 1032; R = 476
    s = table(12, 104, w - R - 36, 742, bad) + ln(w - R - 12, 94, w - R - 12, h - 58) + ln(0, 862, w - R - 12, 862) + keysrow(20, 880, w - R - 52, 76)
    s += goal(w - R + 8, 112, R - 28, 300, '4  SE 雨', bad, 110, 19) + btn(w - R + 8, 426, 220, 60, '前へ', 18) + btn(w - R + 236, 426, 212, 60, '次へ', 18)
    s += mixer(w - R + 8, 504, R - 22, 452)
    return s + padtop(w, bad) + padtabs(w, h, ['本番', 'ミキサー', '設定'])
def pad_p(bad):
    w, h = 1032, 1376
    s = table(12, 104, w - 24, 640, bad, nw=270) + ln(0, 760, w, 760)
    s += goal(20, 780, 500, 420, '4  SE 雨', bad, 130, 20) + btn(20, 1214, 246, 84, '前へ', 20) + btn(274, 1214, 246, 84, '次へ', 20) + mixer(540, 780, 478, 420) + g(540, 1214, r(0, 0, 472, 84, 12, FACE) + t(18, 32, '直前のキュー', 14, SUB) + t(18, 64, '次のシーン', 21, TEXT, 700) + ok_mark(270, 54) + t(286, 60, '2台に届きました', 16, TEXT, 600))
    return s + padtop(w, bad) + padtabs(w, h, ['本番', 'ミキサー', 'キー', '設定'])


# ---------------- Apple Watch 208x248 ----------------
def w_go(bad=False, q=False):
    s = t(14, 58, ('12  雨の音' if q else '3  M1 夜明けの駅'), 15, TEXT, 600) + t(14, 84, '1:03' if q else '0:26', 25, TEXT, 700) + t(78, 83, '残り', 13, SUB)
    s += r(14, 92, 180, 4, 2, LINE) + r(14, 92, 180 * (.68 if q else .8), 4, 2, TEXT)
    s += r(8, 104, 192, 102, 24, KEY, '#6A717B', 1.6) + t(104, 158, 'GO', 46, TEXT, 800, 'middle') + t(104, 188, '13  雷鳴 1' if q else '4  SE 雨', 16, TEXT, 600, 'middle')
    s += (x_mark(24, 222, WARN) + t(38, 227, 'バックアップが応答なし', 13.5, WARN, 700)) if bad else (ok_mark(23, 222, SUB) + t(35, 227, 'メイン', 13, SUB) + ok_mark(94, 222, SUB) + t(106, 227, 'バックアップ', 13, SUB))
    return s
def w_list():
    s = ''
    for j, i in enumerate((2, 3, 4, 5)):
        y = 46 + j * 48; now, nx = i == 2, i == 3
        s += r(6, y, 196, 44, 12, KEY if nx else FACE if now else '#111316', '#6A717B' if nx else 'none') + t(26, y + 28, str(i + 1), 15, SUB, 600, 'middle') + t(44, y + 28, SCENES[i], 16, TEXT, 700 if nx else 500)
        if now: s += t(192, y + 28, '再生中', 12, SUB, 400, 'end')
        if nx: s += t(192, y + 28, '次', 13, TEXT, 700, 'end')
    return s
def w_stop(): return r(8, 48, 192, 128, 24, STOP_BG, STOP, 2) + t(104, 108, '全ノート', 27, STOP, 800, 'middle') + t(104, 142, 'オフ', 27, STOP, 800, 'middle') + t(104, 200, '2台の音を止めます', 14, SUB, 400, 'middle')
def watch(x, y, inner, title, cap, note, page=0):
    s = t(0, -44, cap, 20, INK, 800) + t(0, -20, note, 14, INK2) + r(-12, -12, 232, 272, 62, '#24272c') + r(220, 74, 9, 44, 4, '#3a3e45')
    s += clip(208, 248, 50, r(0, 0, 208, 248, 0, '#000') + inner + r(0, 0, 208, 40, 0, '#000') + t(26, 32, title, 14, SUB, 600) + t(182, 32, '19:42', 15, TEXT, 600, 'end') + ''.join(f'<circle cx="{92+i*12}" cy="240" r="2.6" fill="{TEXT if i==page else FAINT}"/>' for i in range(3)))
    return g(x, y, s, 1.45)


# ---------------- Mac ----------------
class P: pass
def pal(dark):
    p = P()
    p.g, p.f, p.l, p.t, p.s, p.w, p.wb, p.st, p.b, p.bl = (('#1E2023', '#282B2F', '#3C4046', '#F1EFEA', '#A9AEB6', '#F2B33D', '#33290F', '#EF5B5B', '#34383E', '#5B616A') if dark
        else ('#F4F3F0', '#FFFFFF', '#D9D7D1', '#1B1D20', '#5C6168', '#855600', '#FBF0D6', '#B3261E', '#FFFFFF', '#9A9DA3'))
    p.sb = '#3A1A1C' if dark else '#FBEAE8'; return p
def mb(p, x, y, w, s, kind='', h=28):
    f, st, c = {'': (p.b, p.bl, p.t), 'main': (p.t, p.t, p.g), 'stop': (p.sb, p.st, p.st)}[kind]
    return r(x, y, w, h, 7, f, st, 1) + t(x + w / 2, y + h / 2 + 4.7, s, 13, c, 600, 'middle')
def win(p, w, h, title, inner):
    s = r(0, 0, w, h, 12, p.g, '#00000033') + clip(w, h, 12, r(0, 0, w, 38, 0, p.f) + ln(0, 38, w, 38, p.l) + inner)
    return s + ''.join(f'<circle cx="{20+i*20}" cy="19" r="6" fill="{c}"/>' for i, c in enumerate(['#E8695D', '#E9B84A', '#62B554'])) + t(w / 2, 24, title, 13, p.t, 700, 'middle')
def mac_main(dark, mode):
    p = pal(dark); w, h = 600, 500 + (54 if mode == 'lost' else 0); bad = mode == 'lost'
    cols = (['Main Stage Mac', 'この Mac'], ['メイン', 'バックアップ']) if bad else (['この Mac', 'Backup Stage Mac'], ['メイン', 'バックアップ'])
    y = 38; s = ''
    if bad: s += r(0, y, w, 112, 0, p.wb) + x_mark(28, y + 28, p.w) + t(44, y + 35, 'メインの Mac が応答しません（12 秒）', 18, p.w, 700)
    else: s += ok_mark(28, y + 28, p.t) + t(44, y + 35, '2台ともそろっています', 20, p.t, 700)
    s += mb(p, w - 136, y + 13, 116, '全ノートオフ', 'stop', 32); y += 58
    if bad: s += t(44, y + 24, 'この Mac の Live は動いています。', 13.5, p.t) + mb(p, w - 196, y + 4, 176, 'この Mac をメインにする', 'main', 32); y += 54
    s += ln(0, y, w, y, p.l)
    for i in (0, 1):
        x = 150 + i * 218; b = bad and i == 0
        s += t(x, y + 34, cols[0][i], 17, p.w if b else p.t, 700) + t(x, y + 54, cols[1][i] + ('（応答なし）' if b else ''), 13, p.w if b else p.s, 600 if b else 400)
    y += 70; s += ln(20, y, w - 20, y, p.l)
    for lab, a in [('直前のキュー', None), ('Live', '動いています'), ('QLab', '次は 13 雷鳴 1')]:
        H1 = 74 if a is None else 42
        s += t(24, y + (43 if a is None else 27), lab, 13, p.s)
        for i in (0, 1):
            x = 150 + i * 218; lost = bad and i == 0
            if a is None: s += t(x, y + 43, '確かめられません', 14, p.w, 600) if lost else t(x, y + 36, '次のシーン', 20, p.t, 700) + ok_mark(x + 6, y + 53, p.s) + t(x + 17, y + 58, '受け取りました' if bad else ('送りました' if i == 0 else '届きました（2 ms）'), 12.5, p.s)
            else: s += t(x, y + 27, '不明' if lost else a, 14, p.w if lost else p.t, 400)
        y += H1; s += ln(20, y, w - 20, y, p.l)
    s += t(24, y + 27, 'リモコン', 13, p.s) + t(150, y + 27, 'iPhone 1台、Apple Watch', 14, p.t); y += 42; s += ln(20, y, w - 20, y, p.l)
    s += t(24, y + 32, 'キューのキー', 13, p.s); x = 150
    for k in ['↑', '↓', '←', '→', 'Space', 'Return', 'Esc']:
        ww = 28 if len(k) == 1 else 17 + len(k) * 7.4
        s += r(x, y + 14, ww, 26, 6, p.f, p.bl) + t(x + ww / 2, y + 31.5, k, 12.5, p.t, 600, 'middle'); x += ww + 6
    on = not bad
    s += r(w - 62, y + 15, 42, 24, 12, p.t if on else p.l) + f'<circle cx="{w-32 if on else w-50}" cy="{y+27}" r="9.5" fill="{p.g if on else p.f}"/>'
    s += t(150, y + 60, 'この Mac では、押しても出ません（受けるだけ）' if bad else 'どのアプリが前にあっても効きます', 12.5, p.s)
    fy = h - 56
    s += r(0, fy, w, 56, 0, p.f) + ln(0, fy, w, fy, p.l) + mb(p, 20, fy + 14, 96, '接続を切る') + mb(p, 124, fy + 14, 120, '別の Mac…') + mb(p, w - 86, fy + 14, 66, '設定…')
    return win(p, w, h, 'TwinKeys', s)
def mac_setup():
    p = pal(False); w, h = 600, 560
    s = mb(p, w - 136, 51, 116, '全ノートオフ', 'stop', 32) + t(24, 84, 'もう1台の Mac を選んでください', 22, p.t, 800) + t(24, 110, '同じ合言葉（K7MQ2-WX9TP）の Mac だけがつながります。', 13.5, p.s) + ln(20, 130, w - 20, 130, p.l)
    for i, (n, d) in enumerate([('Backup Stage Mac', '前回つないだ Mac'), ('Spare Mac', '同じネットワークにいます')]):
        y = 130 + i * 66; s += t(24, y + 31, n, 17, p.t, 700) + t(24, y + 51, d, 13, p.s) + mb(p, w - 104, y + 19, 84, '接続', 'main' if i == 0 else '') + ln(20, y + 66, w - 20, y + 66, p.l)
    s += t(24, 296, '見つからないとき', 14, p.t, 700) + t(24, 320, '両方の Mac で TwinKeys を開き、同じネットワークにつないでください。', 13.5, p.s) + mb(p, 24, 336, 150, 'IP アドレスで接続…') + mb(p, 182, 336, 128, '合言葉を変える…')
    s += r(20, 392, w - 40, 88, 10, p.wb, p.w) + x_mark(42, 418, p.w) + t(58, 423, 'キーボードの読み取りがまだ許可されていません', 14.5, p.w, 700) + t(58, 446, '許可すると、Live が後ろにあってもキューを出せます。', 13, p.t) + mb(p, w - 180, 442, 144, 'システム設定を開く', 'main')
    fy = h - 56; s += r(0, fy, w, 56, 0, p.f) + ln(0, fy, w, fy, p.l) + mb(p, w - 86, fy + 14, 66, '設定…')
    return win(p, w, h, 'TwinKeys', s)
def mac_desk():
    p = pal(False); w, h = 860, 560; s = r(0, 39, 190, h - 39, 0, '#EBE9E4') + ln(190, 38, 190, h, p.l)
    for i, n in enumerate(['キューのキー', 'Live', 'QLab', '卓（Yamaha）', 'iPhone リモコン', '合言葉', 'アップデート', '一般']):
        y = 52 + i * 34
        if i == 3: s += r(10, y, 170, 30, 7, '#D9D6CF')
        s += t(24, y + 20, n, 13.5, p.t, 700 if i == 3 else 400)
    X = 216; R1 = w - 24
    s += t(X, 78, '卓（Yamaha）', 21, p.t, 800) + t(X, 102, 'メインが止まったとき、もう1台の Mac が卓のフェーダーを上げます。', 13.5, p.s)
    s += t(X, 142, '機種', 13, p.s) + r(X + 50, 124, 96, 28, 7, p.f, p.bl) + t(X + 62, 143, 'QL5', 13.5, p.t, 600) + t(X + 176, 142, 'IP アドレス', 13, p.s) + r(X + 254, 124, 140, 28, 7, p.f, p.bl) + t(X + 266, 143, '192.168.0.128', 13.5) .replace(TEXT, p.t) + ok_mark(X + 414, 138, p.s) + t(X + 426, 143, '2台ともつながっています', 13, p.s)
    c = [X, X + 90, X + 250, X + 420, X + 540]; y = 176
    for x, n in zip(c, ['種類', 'メインの Ch', 'バックアップの Ch', '今の高さ', '']): s += t(x, y + 14, n, 13, p.s)
    y += 24; s += ln(X, y, R1, y, p.l)
    for k, a, an, b, bn, d in [('入力', '1', 'Music L', '9', 'Music L', '-6.0 dB'), ('入力', '2', 'Music R', '10', 'Music R', '-6.0 dB'), ('入力', '3', 'SE', '11', 'SE', '-10.0 dB'), ('ST IN', '1', 'Amb', '2', 'Amb', '-12.0 dB')]:
        s += t(c[0], y + 27, k, 14, p.t)
        for x, n, m in ((c[1], a, an), (c[2], b, bn)): s += r(x, y + 8, 42, 28, 7, p.f, p.bl) + t(x + 21, y + 27, n, 14, p.t, 700, 'middle') + t(x + 52, y + 27, m, 14, p.t)
        s += t(c[3], y + 27, d, 14, p.t, 600) + t(R1, y + 27, '消す', 13, p.s, 400, 'end'); y += 44; s += ln(X, y, R1, y, p.l)
    s += mb(p, X, y + 12, 84, '行を足す') + t(X + 98, y + 31, '番号は卓の画面と同じです。もう1台の Mac にも写ります。', 13, p.s)
    y += 66; s += t(X, y + 16, '切り替え方', 14, p.t, 700)
    for i, (n, d) in enumerate([('確認してから', '「この Mac をメインに」を押したときに動かします'), ('自動', 'メインが3秒応答しないときに動かします')]):
        Y = y + 44 + i * 28; s += f'<circle cx="{X+8}" cy="{Y-5}" r="7" fill="{p.f}" stroke="{p.t if i==0 else p.bl}" stroke-width="{4.5 if i==0 else 1.2}"/>' + t(X + 26, Y, n, 14, p.t, 600) + t(X + 130, Y, d, 13, p.s)
    return win(p, w, h, '設定', s)


def main():
    out = sys.argv[1]; os.makedirs(out, exist_ok=True); F = {}
    n = 440
    F['all-iphone-1'] = page(1370, 1130, 'iPhone 縦（1）　GO とセッション', '画面が台本。上から下へ進み、いまの行だけが開きます。', phone(50, 210, ip_go(), 'GO', '正常なときは無色') + phone(50 + n, 210, ip_go(True), 'GO（バックアップが停止）', '黄色は、困っている所だけ') + phone(50 + 2 * n, 210, ip_session(), 'セッション', 'いまのシーンの中にクリップが開く'))
    F['all-iphone-2'] = page(1370, 1130, 'iPhone 縦（2）　ミキサー・キー・QLab', '同じ場所に、同じ順番で。全ノートオフと鍵は動きません。', phone(50, 210, ip_mixer(), 'ミキサー', '単位は dB。マスターは右に固定') + phone(50 + n, 210, ip_keys(), 'キー', 'メモが主役。2列で押しやすく') + phone(50 + 2 * n, 210, ip_qlab(), 'GO（QLab）', 'Live と同じ形のまま'))
    F['all-iphone-3'] = page(1370, 1130, 'iPhone 縦（3）　メインが止まったとき・つなぐ前', '急ぐときに読む文は1つ、押すボタンも1つ。', phone(50, 210, ip_lost(), 'メインが応答しない', '3秒で出ます') + phone(50 + n, 210, ip_lost(True), '切り替えの確認', '長押しで決まる（押し間違い防止）') + phone(50 + 2 * n, 210, ip_pair(), 'つなぐ前', '見本も同じ画面から'))
    F['all-iphone-land'] = page(960, 1700, 'iPhone 横', '左に台本、右に大きな GO。セッションにはシーンの名前が出ます。', phone(54, 210, il_go(False), 'GO', '正常', 852, 393) + phone(54, 720, il_go(True), 'GO（バックアップが停止）', 'GO の届く先まで書く', 852, 393) + phone(54, 1230, il_session(), 'セッション', 'シーン名を押すと再生', 852, 393))
    F['all-ipad-land'] = page(1480, 2480, 'iPad 横', '台本とクリップを1つの表に。GO・ミキサー・キーも同じ画面で使えます。', phone(52, 210, pad_l(False), '本番', '正常', 1376, 1032, 26, False) + phone(52, 1380, pad_l(True), '本番（バックアップが停止）', '形は変えず、困っている所だけ黄色', 1376, 1032, 26, False))
    F['all-ipad-port'] = page(1136, 1640, 'iPad 縦', '下の空きをなくし、GO とミキサーを手前に置きます。', phone(52, 210, pad_p(False), '本番', '正常', 1032, 1376, 26, False))
    F['all-watch'] = page(1180, 1210, 'Apple Watch', '見るのは一瞬。いまの残り時間、次に鳴る物、GO だけ。', watch(60, 230, w_go(), '', 'GO', '残り時間は線と数字') + watch(440, 230, w_go(True), '', 'GO（異常）', 'バックアップが停止') + watch(820, 230, w_go(q=True), '', 'GO（QLab）', 'Live と同じ形') + watch(60, 770, w_list(), 'シーン', '一覧', '時計と重ならない', 1) + watch(440, 770, w_stop(), '', '止める', '間違えない大きさと色', 2))
    F['all-mac-main'] = page(1300, 1440, 'Mac　メインの画面', '主役は「2台がそろっているか」。左右に並べて見比べます。', g(40, 180, t(0, -20, '本番中（メインの Mac）', 20, INK, 800) + mac_main(False, 'ok')) + g(660, 180, t(0, -20, 'メインが止まった（バックアップの Mac）', 20, INK, 800) + mac_main(True, 'lost')) + g(40, 830, t(0, -20, 'つなぐ前', 20, INK, 800) + mac_setup()) + g(660, 830, t(0, -20, '本番中（ダーク）', 20, INK, 800) + mac_main(True, 'ok')))
    F['all-mac-desk'] = page(960, 780, 'Mac　設定（卓）', '入力欄の高さをそろえ、1行に1つの割り当てが読めるようにします。', g(50, 160, mac_desk()))
    for k, s in F.items(): open(f'{out}/{k}.svg', 'w', encoding='utf-8').write(s)


if __name__ == '__main__':
    main()
