#!/usr/bin/env python3
"""live_demo.py: the hand of the lesson "Voice first" (CQ MixPad Tutorial v26, 29.11.2026).

Marko, 29.11.2026: "when I press play, I hear the voice and I see the mouse moving and opening what's now available in
Ableton Live as demonstration of the system how we do this."

The tutorial runs ONE action per step, under the input guard, while the sentence plays:
    guard run --no-restore --what "Tutorial: ..." -- /usr/bin/python3 live_demo.py <action> [args]
(--no-restore: Live stays in front afterwards, because Live hides a plug-in window as soon as another app is in front.)

Macro Recorder is the only hand (macro do MouseMove / Click). It ONLY points, opens and closes: it never turns a knob,
never chooses a menu row, never saves, never touches the transport. Every place is found on the screen each time
(the window frames by Accessibility, the words by OCR, Pro-Q's frequency scale fitted from its own labels); a step that
cannot find its place stops with "CHECK: ..." and the tutorial pauses and asks.

Exit codes: 0 done (last line "OK ..."), 2 "CHECK: ..." (pause, ask Marko, the step again on PLAY),
130 "ABORTED" (Marko took over: TAKE OVER or Escape; the tutorial stops at once).

Actions:
    preflight                    Live, the set, the tracks and the plug-ins are there; Live is stopped, not recording
    track <NAME>                 the pointer goes to the track's name in the arrangement
    select <NAME>                the track is selected (Live's view, by OSC) so its devices show; the pointer on its name
    dev <part> <NAME>            activator | wrench | title | sidechain | tap  in the Device View of that track
    sc-open <NAME> / sc-close <NAME> <SOURCE>   the Sidechain chooser opened and closed again without a choice,
                                 then read back: it must still say SOURCE
    plug-open <NAME> / plug-close <NAME>        Pro-Q 4's own window by its wrench (closed only if this lesson opened it)
    band <NAME> <Hz>             the band dot at that frequency on the 0 dB line is selected (one still click) and read
    pq <part> <NAME>             gain | spectral | bypass | expand | threshold | sidechain | audition | tilt | density |
                                 attack | release | freq | q   in the selected band's panel
    analyzer <NAME>              the pointer rests on the analyzer button (its panel pops up by itself)
    instances-open <NAME> / instances-close <NAME>   the instance list (its own ✕ closes it)
    restore                      what this lesson opened is closed, the track that was selected is selected again
    read <NAME>                  (tests) everything the lesson shows, read from the screen
"""
import json, math, os, re, struct, subprocess, sys, time, zlib

HOME = os.path.expanduser("~")
sys.path.insert(0, HOME + "/Developer/ABLETON_LIVE_ACTIONS/helpers")
SUPPORT = HOME + "/Library/Application Support/CQMixPadTutorial"
STATE = SUPPORT + "/demo_state.json"
RINGHIDE = SUPPORT + "/ring.hide"          # while it exists the tutorial's ring is not drawn (it must not cover the OCR)
LOG = HOME + "/Library/Logs/cqtutorial.log"
SET = "01 DA BI IMEL PERJE"
LIVE_APP = "Ableton Live 12 Suite"
MACRO = HOME + "/.local/bin/macro"
SPEED = 18                                   # AutoHotkey MouseMove speed: slow enough for the eye to follow
REF_W = 1150.0                               # Pro-Q 4's window width when the offsets below were measured (29.11.2026)


# ---------------------------------------------------------------- small things
def log(line):
    try:
        with open(LOG, "a") as f:
            f.write(time.strftime("%H:%M:%S") + "  DEMO  " + line + "\n")
    except OSError:
        pass


def finish(msg, code=0):
    log(msg)
    print(msg)
    sys.exit(code)


def check(msg):
    finish("CHECK: " + msg, 2)


def load():
    try:
        return json.load(open(STATE))
    except Exception:
        return {}


def save(st):
    os.makedirs(SUPPORT, exist_ok=True)
    json.dump(st, open(STATE, "w"), indent=1)


def macro(*a, timeout=60):
    r = subprocess.run([MACRO, *a], capture_output=True, text=True, timeout=timeout)
    both = (r.stdout + r.stderr).lower()
    if r.returncode == 130 or "overridden" in both or "aborted" in both:
        finish("ABORTED: Marko took over (TAKE OVER or Escape). Nothing more is touched.", 130)
    return r.stdout


def osa(script):
    # the first run from the tutorial asks macOS for "control System Events" (Automation): that question waits for
    # Marko; never wait for it silently (29.11.2026: the first test hung until the guard's 90 s cap)
    try:
        return subprocess.run(["osascript", "-e", script], capture_output=True, text=True, timeout=12).stdout.strip()
    except subprocess.TimeoutExpired:
        check("macOS is asking a permission (CQ MixPad Tutorial and System Events). Please answer it, then press PLAY.")


def frontmost():
    return osa('tell application "System Events" to get name of first process whose frontmost is true')


def front():
    """Live in front (OCR reads the screen, and Live shows a plug-in window only while it is in front)."""
    if frontmost() == "Live":
        return
    subprocess.run(["open", "-a", LIVE_APP])
    for _ in range(30):
        if frontmost() == "Live":
            time.sleep(0.3)
            return
        time.sleep(0.1)
    check("Ableton Live did not come to the front. Please click on Live once, then press PLAY.")


def windows():
    """Live's windows by Accessibility: [(name, x, y, w, h)]"""
    s = ('set o to ""\ntell application "System Events" to tell process "Live"\nrepeat with w in windows\n'
         'set p to position of w\nset z to size of w\n'
         'set o to o & (name of w) & "|" & (item 1 of p) & "|" & (item 2 of p) & "|" & (item 1 of z) & "|" & (item 2 of z) & linefeed\n'
         'end repeat\nend tell\nreturn o')
    out = []
    for line in osa(s).splitlines():
        p = line.split("|")
        if len(p) == 5:
            try:
                out.append((p[0], *map(int, p[1:])))
            except ValueError:
                pass
    return out


def main_window():
    ws = [w for w in windows() if w[0] == SET]
    if not ws:
        check('The set "%s" is not open in Ableton Live. Open it, then press PLAY.' % SET)
    return ws[0][1:]


def plugin_window(name):
    for w in windows():
        if w[0] == "Pro-Q 4/" + name:
            return w[1:]
    return None


def ocr(x, y, w, h):
    """the words on the screen in that rectangle; the tutorial's ring is hidden meanwhile"""
    try:
        os.makedirs(SUPPORT, exist_ok=True)
        open(RINGHIDE, "w").close()
        time.sleep(0.12)
        return json.loads(macro("ocr", "rect:%d,%d,%d,%d" % (x, y, w, h), "--json") or "[]")
    except ValueError:
        return []
    finally:
        try:
            os.remove(RINGHIDE)
        except OSError:
            pass


def glide(st, x, y, rest=0.4):
    macro("do", "MouseMove %d, %d, %d\nSleep %d" % (x, y, SPEED, int(rest * 1000)))
    st["ptr"] = [x, y]


def click(st, x, y):
    """one still click where the pointer already is (no drag: a dragged band dot would move)"""
    glide(st, x, y, 0.35)
    log("click %d,%d (front: %s)" % (x, y, frontmost()))
    macro("do", "Click %d, %d\nSleep 700" % (x, y))


def png_pixels(path):
    """a PNG from screencapture as (width, height, rows of (r, g, b)): the standard library only (8-bit RGB or RGBA)"""
    data = open(path, "rb").read()
    pos, idat, w = 8, b"", 0
    while pos < len(data):
        n, kind = struct.unpack(">I4s", data[pos:pos + 8])
        body = data[pos + 8:pos + 8 + n]
        if kind == b"IHDR":
            w, h, depth, ctype = struct.unpack(">IIBB", body[:10])
        elif kind == b"IDAT":
            idat += body
        pos += 12 + n
    bpp = 4 if ctype == 6 else 3
    raw, stride, rows, prev = zlib.decompress(idat), w * bpp, [], bytearray(w * bpp)
    for y in range(h):
        f, line = raw[y * (stride + 1)], bytearray(raw[y * (stride + 1) + 1:(y + 1) * (stride + 1)])
        for i in range(stride):
            a = line[i - bpp] if i >= bpp else 0
            b = prev[i]
            c = prev[i - bpp] if i >= bpp else 0
            if f == 1: line[i] = (line[i] + a) & 255
            elif f == 2: line[i] = (line[i] + b) & 255
            elif f == 3: line[i] = (line[i] + (a + b) // 2) & 255
            elif f == 4:
                pa, pb, pc = abs(b - c), abs(a - c), abs(a + b - 2 * c)
                line[i] = (line[i] + (a if pa <= pb and pa <= pc else b if pb <= pc else c)) & 255
        rows.append([tuple(line[i:i + 3]) for i in range(0, stride, bpp)])
        prev = line
    return w, h, rows


def title_buttons(left, ty, k=1.0):
    """the round buttons of a device's title bar, found by their colour (not by a guessed distance: on 29.11.2026 a
    click 8 points off opened the parameter panel instead of the plug-in window). Returns the screen x of the orange
    activator and of each dark round button to its right, left to right."""
    x0, y0, W, H = max(0, int(left) - 12), int(ty - 14 * k), int(140 * k), int(28 * k)
    f = SUPPORT + "/titlebar.png"
    macro("capture-rect", "%d,%d,%d,%d" % (x0, y0, W, H), f)
    try:
        w, h, rows = png_pixels(f)
    except Exception:
        return None, [], None
    k = w / float(W)
    # the row of the buttons: where the orange activator is (the capture is taller than the bar, so a wrong guess
    # of the bar's height does not matter)
    oy = [y for y in range(h) for x in range(min(w, int(40 * k))) if rows[y][x][0] > 200 and 110 < rows[y][x][1] < 200 and rows[y][x][2] < 110]
    if not oy:
        return None, [], None
    mid = (min(oy) + max(oy)) // 2
    band = range(max(0, mid - int(6 * w / W)), min(h, mid + int(6 * w / W) + 1))
    def blobs(test):
        cols = [sum(1 for y in band if test(rows[y][x])) for x in range(w)]
        out, start = [], None
        for x, n in enumerate(cols + [0]):
            if n >= 3 * k and start is None: start = x
            if n < 3 * k and start is not None:
                if x - start >= 6 * k: out.append(x0 + (start + x - 1) / 2.0 / k)
                start = None
        return out
    orange = blobs(lambda p: p[0] > 200 and 110 < p[1] < 200 and p[2] < 110)
    dark = blobs(lambda p: max(p) < 48)          # the round buttons are filled near-black (25-37), the bar is 61+
    if not orange:
        return None, [], None
    # the wrench is orange while the plug-in window is open, dark while closed: every round button counts
    rest = sorted([b for b in dark if b > orange[0] + 4] + orange[1:])
    return orange[0], rest, y0 + mid / (h / float(H))


def osc():
    try:
        import liveosc
        return liveosc
    except Exception:
        check("Live's OSC helper (ABLETON_LIVE_ACTIONS/helpers/liveosc.py) is missing on this Mac.")


def ask(addr, *a):
    try:
        return osc().ask(addr, *a)
    except Exception as e:
        return None


def track_index(name):
    n = (ask("/live/song/get/num_tracks") or [0])[0]
    for i in range(n):
        r = ask("/live/track/get/name", i)
        if r and r[-1] == name:
            return i
    return None


def safe_transport():
    """never while Live records; the lesson never plays or stops anything itself"""
    rec = ask("/live/song/get/record_mode")
    srec = ask("/live/song/get/session_record")
    if (rec and rec[0]) or (srec and srec[0]):
        check("Live is recording. The tutorial does not touch Live while it records. Stop the recording, then press PLAY.")


# ---------------------------------------------------------------- Live: tracks and the Device View
def headers(st):
    """the track names at the right of the arrangement (the track headers)"""
    x, y, w, h = main_window()
    found = {}
    for it in ocr(x + int(w * 0.84), y + 60, int(w * 0.16), int(h * 0.45)):
        # the header reads "• GIT2", "D GIT2" or "1 SCRATCH" (OCR reads the track activator in front as a dot, a D or a
        # 1; 29.11.2026) and sometimes "DIDI|": every word of it is a key, the track name is one of them
        for word in re.findall(r"[A-Za-z0-9][A-Za-z0-9-]*", it["text"]):
            found.setdefault(word, (it["cx"], it["cy"]))
    st["headers"] = found
    return found


def act_track(st, name):
    front()
    hs = headers(st)
    if name not in hs:
        check("I cannot see the track %s in Live's arrangement. Show the Arrangement View, then press PLAY." % name)
    glide(st, *hs[name], rest=0.6)
    return "OK track %s at %d,%d" % (name, *hs[name])


def device(st, name, fresh=False):
    """the Device View of the selected track: the anchor is the word Sidechain of Pro-Q 4 (its box is under it)"""
    d = st.get("dev", {}).get(name)
    x, y, w, h = main_window()
    if d and not fresh and d.get("win") == [x, y, w, h]:
        return d
    items = ocr(x, y + h - 300, 640, 260)
    for i, it in enumerate(items):
        if it["text"].strip() == "Sidechain":
            # Live's zoom: the word is 8-11 points high at 100 % (OCR's box jitters), clearly more only when zoomed
            k = 1.0 if it["h"] < 15 else min(2.0, it["h"] / 10.0)
            box = next((b for b in items[i + 1:] if b["cy"] > it["cy"] + 5), None)
            tap = next((b for b in items if b["text"].strip() in ("Pre FX", "Post FX", "Post Mixer")), None)
            d = {"left": it["x"], "cy": it["cy"], "k": k, "win": [x, y, w, h],
                 "box": [box["cx"], box["cy"], box["text"].strip()] if box else None,
                 "tap": [tap["cx"], tap["cy"], tap["text"].strip()] if tap else None}
            st.setdefault("dev", {})[name] = d
            return d
    check("I cannot see Pro-Q 4's Sidechain box under %s. Show Live's Device View (the bottom panel), then press PLAY." % name)


def act_select(st, name):
    safe_transport()
    i = track_index(name)
    if i is None:
        check("There is no track called %s in this set." % name)
    front()
    osc().tell("/live/view/set/selected_track", i)
    time.sleep(0.6)
    hs = headers(st)
    if name in hs:
        glide(st, *hs[name], rest=0.4)
    d = device(st, name, fresh=True)
    save(st)
    return "OK selected %s (track %d); Sidechain box reads %s, tap %s" % (
        name, i + 1, d["box"][2] if d["box"] else "?", d["tap"][2] if d["tap"] else "?")


def ensure_selected(st, name):
    i = track_index(name)
    sel = ask("/live/view/get/selected_track")
    if sel is None or sel[-1] != i:
        act_select(st, name)


def dev_point(d, part):
    k, left, top = d["k"], d["left"], d["cy"] - 18 * d["k"]   # the device's title bar is 18 points above "Sidechain"
    if part in ("activator", "fold", "wrench", "title"):
        act, buttons, y = title_buttons(left, top, k)
        if act is None or len(buttons) < 2:
            return None
        # left to right: the activator (orange), the fold triangle, the wrench (the plug-in window), then the name
        return {"activator": act, "fold": buttons[0], "wrench": buttons[1], "title": buttons[1] + 26 * k}[part], y
    if part == "sidechain" and d["box"]:
        return d["box"][0], d["box"][1]
    if part == "tap" and d["tap"]:
        return d["tap"][0], d["tap"][1]
    return None


def act_dev(st, part, name):
    front()
    ensure_selected(st, name)
    d = device(st, name)
    p = dev_point(d, part)
    if not p:
        check("I cannot find the %s of Pro-Q 4 under %s." % (part, name))
    glide(st, int(p[0]), int(p[1]), rest=0.6)
    return "OK pointing at the %s of Pro-Q 4 on %s" % (part, name)


def act_sc_open(st, name):
    front()
    ensure_selected(st, name)
    d = device(st, name)
    if not d["box"]:
        check("I cannot find the Sidechain box under %s." % name)
    st["sc_before"] = d["box"][2]
    click(st, d["box"][0], d["box"][1])
    st["sc_open"] = name
    save(st)
    return "OK the Sidechain chooser of %s is open (it read %s); nothing is chosen" % (name, d["box"][2])


def act_sc_close(st, name, source):
    front()
    d = device(st, name)
    if st.get("sc_open") == name:
        click(st, d["box"][0], d["box"][1])                  # the same box again closes Live's pop-up without a choice
        st["sc_open"] = None
    glide(st, d["box"][0] + 260, d["box"][1] - 60, rest=0.3)  # out of the way of the reading
    now = device(st, name, fresh=True)
    got = now["box"][2] if now["box"] else "?"
    if got != source:
        macro("do", 'Send "{Esc}"\nSleep 400')               # a pop-up still open: Escape closes it without a choice
        now = device(st, name, fresh=True)
        got = now["box"][2] if now["box"] else "?"
    save(st)
    if got != source:
        check("The Sidechain box of %s reads %s, not %s. I did not choose anything; please look at it." % (name, got, source))
    return "OK the Sidechain chooser is closed; the box still reads %s" % got


# ---------------------------------------------------------------- Pro-Q 4's window
def act_plug_open(st, name):
    front()
    title = "Pro-Q 4/" + name
    if plugin_window(name):
        return "OK %s was already open (it stays open)" % title
    ensure_selected(st, name)
    d = device(st, name, fresh=True)
    p = dev_point(d, "wrench")
    if not p:
        check("I cannot find the wrench of Pro-Q 4 on %s." % name)
    click(st, int(p[0]), int(p[1]))
    for _ in range(30):
        if plugin_window(name):
            break
        time.sleep(0.1)
    if not plugin_window(name):
        # not the window: if the parameter panel opened instead (the word Configure appears), the same click closes it
        x, y, w, h = main_window()
        if any(it["text"].strip() == "Configure" for it in ocr(x, int(p[1]) - 12, 640, 24)):
            macro("do", "Click %d, %d\nSleep 600" % (int(p[0]), int(p[1])))
            log("the click opened the parameter panel: closed again")
        check("Pro-Q 4's window on %s did not open. Nothing was changed. Is its device shown in Live's Device View?" % name)
    st.setdefault("opened", [])
    if name not in st["opened"]:
        st["opened"].append(name)
    save(st)                                               # known at once: restore closes it even if a later step fails
    time.sleep(0.5)
    calibrate(st, name)
    save(st)
    return "OK %s is open" % title


def calibrate(st, name):
    """Pro-Q's frequency scale and its 0 dB line, read from its own labels (no fixed coordinates)"""
    pw = plugin_window(name)
    if not pw:
        check("Pro-Q 4's window on %s is not open." % name)
    wx, wy, ww, wh = pw
    hz = {"20": 20, "50": 50, "100": 100, "200": 200, "500": 500, "1k": 1000, "2k": 2000, "5k": 5000, "10k": 10000, "20k": 20000}
    pts, bar = [], {}
    for it in ocr(wx, wy + wh - 62, ww, 62):
        t = it["text"].strip()
        if t in hz and it["cy"] < wy + wh - 24:
            pts.append((math.log10(hz[t]), it["cx"] - wx))
        bar[t] = [it["cx"] - wx, it["cy"] - wy]
    if len(pts) < 3:
        check("I cannot read Pro-Q 4's frequency scale on %s. Is its whole window on the screen?" % name)
    n = len(pts); sx = sum(p[0] for p in pts); sy = sum(p[1] for p in pts)
    sxx = sum(p[0] ** 2 for p in pts); sxy = sum(p[0] * p[1] for p in pts)
    b = (n * sxy - sx * sy) / (n * sxx - sx * sx); a = (sy - b * sx) / n
    y0 = curve_y(wx + a + b * math.log10(30), wy, wh)          # the yellow result curve, flat at the far left
    if y0 is None:
        check("I cannot see Pro-Q 4's result curve on %s." % name)
    y0 -= wy
    st.setdefault("cal", {})[name] = {"a": a, "b": b, "y0": y0, "win": list(pw), "bar": bar}
    log("calibrated %s: x = %.1f + %.1f log10(Hz), curve at y %.1f, bottom bar %s" % (name, a, b, y0, sorted(bar)))
    return st["cal"][name]


def curve_y(x, wy, wh):
    """the screen y of Pro-Q's yellow result curve beside x (the dot of a band sits on it): the small decibel labels
    are too faint for OCR (29.11.2026), the curve is not"""
    x0, y0, W, H = int(x) - 16, wy + 40, 33, int(wh * 0.75)
    f = SUPPORT + "/curve.png"
    macro("capture-rect", "%d,%d,%d,%d" % (x0, y0, W, H), f)
    try:
        w, h, rows = png_pixels(f)
    except Exception:
        return None
    k = h / float(H)
    ys = []
    for col in (0, 1, w - 2, w - 1):
        hit = [y for y in range(h) if rows[y][col][0] > 190 and rows[y][col][1] > 130 and rows[y][col][2] < 110]
        if hit:
            ys.append(sum(hit) / float(len(hit)))
    if not ys:
        return None
    ys.sort()
    return y0 + ys[len(ys) // 2] / k


def cal(st, name):
    c = st.get("cal", {}).get(name)
    pw = plugin_window(name)
    if not pw:
        # a jump straight to a later step (→ in the tutorial): the window is opened first, as the lesson would have
        act_plug_open(st, name)
        pw = plugin_window(name)
    if not pw:
        check("Pro-Q 4's window on %s is not open (it shows only while Live is in front)." % name)
    if not c or c["win"][2:] != list(pw)[2:]:
        c = calibrate(st, name)
    return c, pw


def act_band(st, name, hz):
    front()
    c, (wx, wy, ww, wh) = cal(st, name)
    x = wx + c["a"] + c["b"] * math.log10(float(hz))
    y = curve_y(x, wy, wh)
    if y is None:
        check("I cannot see Pro-Q 4's curve at %s Hz." % hz)
    click(st, int(round(x)), int(round(y)))
    time.sleep(0.4)
    # the band's own values, shown in a bubble above the dot while the pointer is on it
    words = [it["text"].strip() for it in ocr(int(x) - 140, int(y) - 100, 280, 92)]
    st["band"] = {"name": name, "hz": hz, "read": words}
    # the band panel: found by its GAIN label, every icon of the panel is placed from there
    panel = {}
    for it in ocr(wx, wy + int(wh * 0.68), ww, int(wh * 0.27)):
        t = it["text"].strip()
        if t in ("GAIN", "FREQ", "Q"):
            panel[t] = [it["cx"], it["cy"]]
    if "GAIN" not in panel:
        check("Band %s Hz on %s did not show its panel. Nothing was changed." % (hz, name))
    st["panel"] = panel
    save(st)
    return "OK band at %s Hz on %s selected; it reads: %s" % (hz, name, " / ".join(words))


# offsets from the GAIN label, in points at a 1150-point-wide Pro-Q window (measured 29.11.2026 on bands 1 and 2)
PANEL = {"gain": (0, -46), "spectral": (0, -98), "bypass": (-30, -93), "clear": (-54, -90), "expand": (36, -98),
         "threshold": (62, -97), "sidechain": (92, -97), "audition": (122, -97), "tilt": (150, -93),
         "density": (123, -68), "attack": (100, -29), "release": (145, -29)}


def act_pq(st, part, name, hz=None):
    front()
    c, (wx, wy, ww, wh) = cal(st, name)
    if hz and (str((st.get("band") or {}).get("hz")) != str(hz) or not st.get("panel")):
        act_band(st, name, hz)                               # the band this step talks about, selected first
    pn = st.get("panel")
    if not pn or "GAIN" not in pn:
        check("No band of Pro-Q 4 is selected on %s." % name)
    k = ww / REF_W
    if part in ("freq", "q"):
        lab = pn.get(part.upper())
        if not lab:
            check("I cannot find the %s knob." % part.upper())
        x, y = lab[0], lab[1] - 46 * k
    else:
        dx, dy = PANEL[part]
        x, y = pn["GAIN"][0] + dx * k, pn["GAIN"][1] + dy * k
    glide(st, int(x), int(y), rest=0.6)
    save(st)
    return "OK pointing at %s in the band panel" % part


def act_analyzer(st, name):
    front()
    c, (wx, wy, ww, wh) = cal(st, name)
    bar = c["bar"]
    key = next((t for t in bar if t.startswith("Post") or t.startswith("Pre") or t == "Off"), None) or \
          next((t for t in bar if t.startswith("Analyzer")), None)
    if not key:
        check("I cannot find the analyzer button in Pro-Q 4's bottom bar.")
    glide(st, wx + bar[key][0], wy + bar[key][1], rest=1.5)   # its panel pops up by itself while the pointer rests
    return "OK resting on the analyzer button (%s)" % key


def act_instances_open(st, name):
    front()
    c, (wx, wy, ww, wh) = cal(st, name)
    if name not in c["bar"]:
        check("I cannot find the instance button (%s) in Pro-Q 4's bottom bar." % name)
    click(st, wx + c["bar"][name][0], wy + c["bar"][name][1])
    st["instances"] = name
    time.sleep(0.6)                                          # the list draws itself first
    seen = [w for it in ocr(wx, wy + 60, int(ww * 0.4), wh - 60) for w in re.findall(r"[A-Z0-9][A-Za-z0-9-]+", it["text"])]
    save(st)
    return "OK the instance list is open; it shows: %s" % ", ".join(t for t in seen if t not in ("Help", "Search"))


def act_instances_close(st, name):
    front()
    pw = plugin_window(name)
    if not pw:
        check("Pro-Q 4's window on %s is not open." % name)
    wx, wy, ww, wh = pw
    k = ww / REF_W
    if st.get("instances") == name:
        # the list's own ✕ at its top right (measured 29.11.2026: 19 points from the right edge, 38 below the top);
        # never a click inside the list: at its larger zoom the curves there can be edited
        click(st, int(wx + ww - 19 * k), int(wy + 38 * k))
        st["instances"] = None
    time.sleep(0.4)
    back = [it["text"].strip() for it in ocr(wx, wy + wh - 40, ww, 40)]
    save(st)
    if not any(t.startswith("Analyzer") for t in back):
        check("The instance list of Pro-Q 4 did not close. Please close it with the ✕ at its top right.")
    return "OK the instance list is closed"


def act_plug_close(st, name):
    if name not in st.get("opened", []):
        return "OK Pro-Q 4/%s was open before the lesson: it stays open" % name
    front()
    if plugin_window(name):
        ensure_selected(st, name)
        d = device(st, name, fresh=True)
        p = dev_point(d, "wrench")
        if p:
            click(st, int(p[0]), int(p[1]))
        for _ in range(20):
            if not plugin_window(name):
                break
            time.sleep(0.1)
    if plugin_window(name):
        check("Pro-Q 4's window on %s did not close. Please close it with its wrench." % name)
    st["opened"].remove(name)
    save(st)
    return "OK Pro-Q 4/%s is closed again" % name


# ---------------------------------------------------------------- start and end
def act_preflight(st):
    if subprocess.run(["pgrep", "-x", "Live"], capture_output=True).returncode != 0:
        check("Ableton Live is not running. Open the set %s, then press PLAY." % SET)
    if ask("/live/song/get/num_tracks") is None:
        check("Live does not answer on its OSC port (AbletonOSC). Is Ableton Live Assistant running?")
    main_window()
    safe_transport()
    play = ask("/live/song/get/is_playing")
    if play and play[0]:
        check("Live is playing. The tutorial does not stop your playback: stop it yourself, then press PLAY.")
    missing = []
    for name in ("GIT2", "DIDI"):
        i = track_index(name)
        if i is None:
            missing.append("the track " + name)
            continue
        devs = ask("/live/track/get/devices/name", i) or []
        if "Pro-Q 4" not in devs:
            missing.append("Pro-Q 4 on " + name)
    if missing:
        check("This lesson shows the setup in %s, but I cannot find %s." % (SET, " and ".join(missing)))
    sel = ask("/live/view/get/selected_track")
    st.clear()
    st.update({"selected": sel[-1] if sel else None, "opened": [], "plugins_before": [w[0] for w in windows() if w[0] != SET],
          "started": time.strftime("%Y-%m-%d %H:%M:%S")})
    save(st)
    front()
    return "OK the set, GIT2 and DIDI with Pro-Q 4 are there; Live is stopped; selected track %s" % st["selected"]


def act_restore(st):
    done = []
    if st.get("sc_open"):
        act_sc_close(st, st["sc_open"], st.get("sc_before") or "DIDI")
    for name in list(st.get("opened", [])):
        if st.get("instances") == name:
            act_instances_close(st, name)
        done.append(act_plug_close(st, name))
    if st.get("selected") is not None:
        osc().tell("/live/view/set/selected_track", int(st["selected"]))
        done.append("track %d selected again" % (int(st["selected"]) + 1))
    st["opened"] = []
    save(st)
    return "OK restored: " + "; ".join(done)


def act_read(st, name):
    """for the tests: what the lesson shows, read from the screen (selects bands, changes nothing)"""
    lines = [act_select(st, name), act_plug_open(st, name), act_band(st, name, 250), act_band(st, name, 3000)]
    c = st["cal"][name]
    lines.append("bottom bar: " + ", ".join(sorted(c["bar"])))
    return "OK " + " | ".join(lines)


def main():
    a = sys.argv[1:]
    if not a:
        finish(__doc__, 1)
    st = load()
    act = a[0]
    try:
        if act == "preflight":
            msg = act_preflight(st)
        elif act == "track":
            msg = act_track(st, a[1])
        elif act == "select":
            msg = act_select(st, a[1])
        elif act == "dev":
            msg = act_dev(st, a[1], a[2])
        elif act == "sc-open":
            msg = act_sc_open(st, a[1])
        elif act == "sc-close":
            msg = act_sc_close(st, a[1], a[2])
        elif act == "plug-open":
            msg = act_plug_open(st, a[1])
        elif act == "plug-close":
            msg = act_plug_close(st, a[1])
        elif act == "band":
            msg = act_band(st, a[1], a[2])
        elif act == "pq":
            msg = act_pq(st, a[1], a[2], a[3] if len(a) > 3 else None)
        elif act == "analyzer":
            msg = act_analyzer(st, a[1])
        elif act == "instances-open":
            msg = act_instances_open(st, a[1])
        elif act == "instances-close":
            msg = act_instances_close(st, a[1])
        elif act == "restore":
            msg = act_restore(st)
        elif act == "read":
            msg = act_read(st, a[1])
        else:
            finish("unknown action " + act, 1)
    except subprocess.TimeoutExpired:
        check("Macro Recorder did not answer in time. Is it running?")
    save(st)
    finish(msg)


if __name__ == "__main__":
    main()
