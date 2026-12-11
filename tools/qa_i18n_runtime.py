#!/usr/bin/env python3
"""Open the actual LÖVE UI at a selected size on a disposable Linux runner."""
from math import floor
import os
import shutil
import signal
import subprocess
import tempfile
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageStat

ROOT = Path(__file__).resolve().parents[1]
SIZE = os.environ.get("PORTS_QA_SIZE", "640x480")
assert SIZE in ("640x480","480x640","720x720","1280x720","720x1280"), SIZE
WIDTH, HEIGHT = map(int,SIZE.split("x"))
OUT = ROOT / "dist" / ("qa_i18n_runtime" if SIZE=="640x480" else "qa_i18n_"+SIZE)
OUT.mkdir(parents=True, exist_ok=True)
LANGS = ("pt-BR", "en", "es", "ru") if SIZE=="640x480" else ("pt-BR",)
OPTIONAL = ("frame", "aurora", "metro360")
SYSTEM_THEMES = {"windowsxp", "windows7", "windowsvista", "ubuntu", "xbox360metro", "seriesx", "ps4", "ps5"}
LEGACY = ("default", "neongrid", "wiiblue", "pastel")
RETIRED = ("rebel", "windowsxp", "windows7", "windowsvista", "ubuntu", "prism", "cinema", "terminal", "sakura", "seriesx", "ps4", "ps5")
THEMES = ("voltage", "forcejedi", "forcesith") + OPTIONAL + LEGACY
SCREENS = ("menu", "sections", "store", "details", "settings", "downloads", "themes")


def check_brand_box(name, shot, image, box):
    # Convert from the logical UI into the actual panel, including pillarboxing.
    if WIDTH<HEIGHT:
        shot=shot.transpose(Image.Transpose.ROTATE_90)
    width, height = shot.size
    ui_height = 640 if width == height else 480
    scale = min(width / 640, height / ui_height)
    ox, oy = (width - 640*scale)/2, (height - ui_height*scale)/2
    x, y, w, h = box
    zoom = min(w/image.width, h/image.height)
    draw_w, draw_h = image.width*zoom, image.height*zoom
    x += floor((w - draw_w)/2)
    y += floor((h - draw_h)/2)
    bounds = (round(ox+x*scale), round(oy+y*scale),
              round(ox+(x+draw_w)*scale), round(oy+(y+draw_h)*scale))
    actual = shot.crop(bounds).convert("RGB")
    expected = image.resize(actual.size, Image.Resampling.BILINEAR)
    mask = expected.getchannel("A").point(lambda a: 255 if a > 245 else 0).filter(ImageFilter.MinFilter(3))
    # Only the opaque artwork is compared. One logical pixel of smoothing
    # accounts for SDL filtering and subpixel placement on the physical panel.
    blur = ImageFilter.GaussianBlur(scale)
    delta = ImageChops.difference(actual.filter(blur), expected.convert("RGB").filter(blur))
    error = max(ImageStat.Stat(delta, mask).mean)
    if error >= 22:
        # Keep the original assertion. Log enough geometry to distinguish
        # misplaced output, reversed rotation, and clipping on remote runners.
        rgb = shot.convert("RGB")
        bbox = rgb.point(lambda v: 255 if v > 12 else 0).getbbox()
        print("BRAND_DIAGNOSTIC", SIZE, name, "bounds", bounds, "nonblack", bbox,
              "center", rgb.getpixel((width//2,height//2)),
              "actual", ImageStat.Stat(actual,mask).mean,
              "expected", ImageStat.Stat(expected.convert("RGB"),mask).mean, flush=True)
    assert error < 22, (name, shot.size, box, error)

def check_brand_captures():
    slots = []
    for theme in THEMES:
        about = (16,52,140,90) if theme in ("frame","rebel") else (21,52,143,90)
        slots.append((theme, "about", "about", about))
        if theme != "rebel":  # Rebel has its own typographic loading screen.
            splash = (155,65,330,155) if theme == "frame" else (170,70,300,170)
            slots.append((theme, "splash", "splash_hd", splash))
    slots.extend((
        ("frame", "sections", "header", (4,2,126,36)),
        ("aurora", "sections", "header", (3,2,100,37)),
    ))
    for theme, screen, variant, box in slots:
        name = f"{theme}_pt-BR_{screen}"
        with Image.open(OUT/(name+".png")) as shot:
            with Image.open(ROOT/"src/assets/logo"/f"logo_{variant}.png") as logo:
                check_brand_box(name, shot, logo, box)
    print(f"PASS {len(slots)} on-screen brand checks, {SIZE}")


with tempfile.TemporaryDirectory(prefix="r36-i18n-") as tmp:
    root = Path(tmp)
    src = root / "src"
    shutil.copytree(ROOT / "src", src)
    # Xvfb supplies a real SDL desktop of the requested dimensions. Exercise
    # production fullscreen negotiation and panel detection without overrides.
    # In unattended QA only, fail immediately rather than waiting on the
    # interactive crash screen for a controller button that never arrives.
    main=src/"main.lua"
    content=main.read_text(encoding="utf-8")
    main.write_text("""io.stdout:setvbuf("line")
print("[QA] main.lua loaded")
"""+content+"""
function love.errorhandler(msg)
  io.stderr:write("[QA FATAL] ", tostring(msg), "\\n", debug.traceback(), "\\n")
  io.stderr:flush()
  return function() return 1 end
end
""",encoding="utf-8")
    # Only the disposable copy has remote URLs disabled. Never access the OTA
    # or production catalog during a graphical smoke test.
    conf = src / "config.lua"
    text = conf.read_text(encoding="utf-8")
    pos = text.rfind("return C")
    assert pos >= 0
    conf.write_text(text[:pos] + """
C.UPDATE_URL = ""
C.STATS_API_URL = ""
C.STATS_DISCOVERY_URL = ""
C.CATALOG_URL = ""
C.THEMES_CATALOG_URL = ""
C.ES_THEMES_URL = ""
""" + text[pos:], encoding="utf-8")
    # Additional fixture captures exercise the textured case path, not only placeholders.
    # These are synthetic QA images; never ship them or use them as the theme preview.
    fixtures = src / "qa_casefixtures"
    fixtures.mkdir()
    for name, size, color in (
        ("portrait", (300,450), "#B24B25"),
        ("square", (360,360), "#276B83"),
        ("landscape", (480,270), "#576C2E"),
    ):
        im = Image.new("RGB",size,color)
        draw = ImageDraw.Draw(im)
        draw.rectangle((5,5,size[0]-6,size[1]-6),outline="white",width=5)
        draw.ellipse((size[0]*.30,size[1]*.25,size[0]*.70,size[1]*.75),outline="#F8EAD5",width=6)
        draw.text((15,15),"QA "+name.upper(),fill="white")
        im.save(fixtures/(name+".png"))
    # Network diagnostic fixture: exercise the real renderer without contacting external hosts.
    netdiag = src / "ui/screens/netdiag.lua"
    nd = netdiag.read_text(encoding="utf-8")
    anchor = "  self:start()\nend"
    assert nd.count(anchor) == 1
    netdiag.write_text(nd.replace(anchor, """  self.running=false
  self.d={wifi={iface="wlan0",oper="up"},ssid={value="QA"},ip={connected=true,ip="192.0.2.10",iface="wlan0",wireless=true},gateway={value="192.0.2.1"},dns={value={"192.0.2.1"}},signal={value={quality=75,dbm=-45}},internet={ok=true,ip_ok=true,name_ok=true,ip_ms=12,name_ms=15},github={ok=true,dns_ok=true,tcp_ok=true,tcp_ms=18,method="QA",https=true,code=200}}
end""",1),encoding="utf-8")
    dev = src / "dev/autotest.lua"
    devcode = dev.read_text(encoding="utf-8")
    marker = '  elseif cmd == "installoptional" then'
    assert marker in devcode
    dev.write_text(devcode.replace(marker, """
  elseif cmd == "assertpanel" then
    local D=require("core.display");local w,h=love.graphics.getDimensions()
    local full,mode=love.window.getFullscreen()
    assert(full and mode=="desktop" and w.."x"..h==arg and D.width==w and D.height==h,
      "fullscreen mismatch "..w.."x"..h.." "..tostring(mode))
    assert(D.label()==arg,"selected output "..arg.." but physical size "..D.label().." via "..D.physical_source)
    assert(D.turn==(w<h and 1 or 0))
  elseif cmd == "viewfixture" then
    local V=require("core.port_view");local P=require("core.prefs");local T=require("ui.theme")
    local cur=A.app.current();assert(cur and cur.name=="store")
    local key=V.key(T.style)
    if arg=="restore" then P.set(key,A.saved_view);A.saved_view=nil
    else A.saved_view=P.get(key);P.set(key,arg)end
    cur.cv_pos,cur.cg_scroll,cur.aurora_pos,cur.rebel_cat=cur.sel,nil,cur.sel,false
  elseif cmd == "assertwifisettings" then
    local L = require("lib.i18n").L
    local rows = require("ui.settings_defs").BY_ID.network.rows
    local manage
    for _, row in ipairs(rows) do
      if row.label == L("Gerenciar Wi-Fi") then manage = row; break end
    end
    assert(manage, "Wi-Fi settings action missing")
    local function check(status, expected)
      assert(manage.value({wst=status}) == expected, "incorrect Wi-Fi status in settings")
    end
    check({backend="archr", available=true, running=true, radio=true, connected=true, connection="QA ArchR"}, "QA ArchR")
    check({backend="archr", available=true, running=true, radio=true, connected=false}, L("não conectado"))
    check({backend="archr", available=true, running=true, radio=false}, L("Wi-Fi desativado"))
    check({backend="archr", available=true, running=false}, L("indisponível"))
    check({backend="nmcli", nmcli=true, available=true, running=true, connected=true, connection="QA NM"}, "QA NM")
    check({available=false}, L("indisponível"))
    print("[autotest] WIFI_SETTINGS_OK")
  elseif cmd == "assertubuntu" then
    assert(require("ui.ubuntu_palette").dark()==(arg=="dark"),"Ubuntu appearance did not change")
  elseif cmd == "assertview" then
    local cur=A.app.current();assert(cur and cur.name=="store" and cur:view_mode()==arg,"unexpected view "..arg)
  elseif cmd == "toolcovers" then
    local T=require("core.tools");local C=require("ui.tool_covers")
    assert(#T.LIST==5)
    local seen={}
    for _,p in ipairs(T.LIST)do
      local im=C.get(p);assert(im and im:getWidth()==180 and im:getHeight()==248 and not seen[im])
      seen[im]=true
    end
  elseif cmd == "rankfixture" then
    local Stats=require("core.download_stats")
    if arg=="on" then
      local Cat=require("core.catalog");local source=Cat.catalog_source();local rows={}
      for _,p in ipairs(Cat.ports)do
        if not p.builtin and p.id and Cat.by_id[p.id] then
          rows[#rows+1]={catalog=source,port_id=p.id,downloads=100-#rows}
          if #rows==5 then break end
        end
      end
      assert(#rows==5,"not enough QA ports")
      A.rank_original=Stats.get_top;Stats.get_top=function()return rows end
    else Stats.get_top=A.rank_original;A.rank_original=nil end
  elseif cmd == "casefixtures" then
    local C=require("core.covers")
    if arg=="on" then
      local images={}
      for i,name in ipairs({"portrait","square","landscape"}) do
        images[i]=love.graphics.newImage("qa_casefixtures/"..name..".png")
      end
      A.case_original_get=C.get
      C.get=function(p)
        if not p or p.builtin then return nil end
        local idx=1
        if p.id~="the-cat-lady" then
          local id=tostring(p.id or p.name or "")
          local sum=0
          for j=1,#id do sum=sum+id:byte(j) end
          idx=sum%3+1
        end
        A.case_hits=(A.case_hits or 0)+1
        return images[A.case_fixed or idx]
      end
    elseif arg=="portrait" or arg=="square" or arg=="landscape" then
      A.case_fixed=({portrait=1,square=2,landscape=3})[arg]
    else
      A.case_fixed=nil
      assert((A.case_hits or 0)>0,"case fixtures never rendered")
      C.get=A.case_original_get
      A.case_original_get=nil
      print("[autotest] CASE_TEXTURES_DRAWN "..tostring(A.case_hits))
    end
""" + marker,1),encoding="utf-8")
    home = root / "home"
    data = root / "data"
    save = data / "love" / "r36sportsbrstore"
    save.mkdir(parents=True)
    home.mkdir()
    # Exercise legacy and retired themes using only disposable files.
    installed=save/"user_themes"
    installed.mkdir()
    for id in LEGACY:
        shutil.copytree(src/"theme_updates"/id,installed/id)
    import json
    for id in RETIRED:
        folder=installed/id
        folder.mkdir()
        meta=json.loads((src/"optional_themes/frame/theme.json").read_text())
        meta["id"]=id
        (folder/"theme.json").write_text(json.dumps(meta),encoding="utf-8")
    (save/"theme.txt").write_text("prism",encoding="utf-8")
    (save / "settings.txt").write_text(
        "language=pt-BR\ndisclaimer_ok=1\ncat_auto=0\nupd_notify=0\nmusic=0\nanim=0\n",
        encoding="utf-8")
    ports = root / "ports"
    app = ports / "r36sportsbrstore"
    app.mkdir(parents=True)
    # Use the shipped files, but never operate on real SD cards.
    shutil.copytree(ROOT / "port" / "r36sportsbrstore", app, dirs_exist_ok=True)
    script = root / "commands.txt"
    commands = ["waitscreen disclaimer", "press a", "waitscreen menu", "wait 0.3"]
    expected = []
    commands += ["assertpanel "+SIZE,"assertstate pt-BR voltage menu", "assertwifisettings"]
    # Validate the actual optional installation path; fresh installs contain neither theme.
    commands += ["installoptional "+id for id in OPTIONAL] + ["wait 0.2"]
    for theme in THEMES:
        commands += ["theme " + theme]
        for lang in LANGS:
            commands += ["lang " + lang, "closedialog", "wait 0.2"]
            screens=SCREENS + (("settings_cat","theme_store","language","disclaimer","splash","about") if theme in OPTIONAL or theme=="rebel" else ())
            if lang=="pt-BR" and "about" not in screens:
                screens += ("splash","about")
            if theme in ("rebel","frame","windowsxp","windows7","windowsvista","ubuntu"):
                screens += ("categories","search","news","ranking","infolist","textview","textinput","updmgr","update","battery","sdmaint","ftp","streamrec","netdiag")
            for screen in screens:
                if screen == "store":
                    commands += ['pushjson store {"section":"games","filter":"all"}']
                elif screen == "details":
                    commands += ["pushport the-cat-lady"]
                elif screen == "settings_cat":
                    commands += ['pushjson settings_cat {"id":"appearance"}']
                elif screen == "language":
                    commands += ['pushjson language {"first":false}']
                elif screen == "disclaimer":
                    commands += ['pushjson disclaimer {"view_only":true}']
                elif screen == "splash":
                    commands += ['pushjson splash {"steps":[]}']
                elif screen == "infolist":
                    commands += ['pushjson infolist {"title":"QA Rebel","items":[{"text":"Item A","sub":"QA"},{"text":"Item B","tag":"OK","detail":"QA"}]}']
                elif screen == "textview":
                    commands += ['pushjson textview {"title":"QA Rebel","text":"Rebel QA\\nSecond line"}']
                elif screen == "textinput":
                    commands += ['pushjson textinput {"title":"QA Rebel","mode":"full","value":"QA","secret":true}']
                elif screen != "menu":
                    commands += ["push " + screen]
                commands += ["wait 0.15", f"assertstate {lang} {theme} {screen}"]
                name = f"{theme}_{lang}_{screen}"
                expected.append(name)
                commands += ["shot " + name]
                if theme in ("windowsxp","windows7","windowsvista","ubuntu") and screen=="menu":
                    commands += ["press y","wait 0.15"]
                    expected.append(name+"_desktop")
                    commands += ["shot "+name+"_desktop","press y","wait 0.15","press right","press left"]
                if theme=="ubuntu" and screen=="menu":
                    commands += ["press r1","wait 0.15","shot "+name+"_quick","press a","assertubuntu dark","press b", "wait 0.15","push settings","wait 0.25","shot "+name+"_dark_settings","pop","press r1","press a","assertubuntu light","press b","wait 0.15"]
                    expected += [name+"_quick",name+"_dark_settings"]
                if theme=="windowsvista" and screen=="menu":
                    commands += ["press r3","wait 0.25","shot "+name+"_metrics","press r3","wait 0.25","shot "+name+"_devices","press r3"]
                    expected += [name+"_metrics",name+"_devices"]
                if theme in ("windows7","windowsvista","ubuntu") and screen=="menu":
                    commands += ["press x","waitscreen search",f"assertstate {lang} {theme} search","wait 0.15"]
                    expected.append(name+"_search")
                    commands += ["shot "+name+"_search","pop"]
                if theme in ("windows7","windowsvista","ubuntu") and screen=="settings":
                    commands += ["press down","wait 0.2","press right","wait 0.15",f"assertstate {lang} {theme} settings"]
                    expected.append(name+"_options")
                    commands += ["shot "+name+"_options","press b","press up","wait 0.15",f"assertstate {lang} {theme} settings"]
                if screen=="store" and lang=="pt-BR":
                    modes=["grid"] if theme in ("windows7","windowsvista") else ["grid","showcase"]
                    if theme=="xbox360metro": modes.append("native")
                    if theme not in SYSTEM_THEMES:
                        modes.append("coverflow")
                    else:
                        default_view = "native" if theme=="xbox360metro" else "grid"
                        commands += ["viewfixture coverflow", "assertview "+default_view, "viewfixture restore"]
                    commands += ["viewfixture list","assertview list","wait 0.12"]
                    for mode in modes:
                        commands += ["press r2","wait 0.18","assertview "+mode,"shot "+name+"_"+mode]
                        expected.append(name+"_"+mode)
                    commands += ["press r2","assertview list","viewfixture restore","wait 0.12"]
                if theme in ("windows7","windowsvista") and screen=="store":
                    commands += ["viewfixture list","wait 0.15","assertview list"]
                    expected.append(name+"_list")
                    commands += ["shot "+name+"_list","viewfixture restore","press right","press left"]
                if theme=="rebel" and screen=="sections":
                    commands += ["press down","press right","wait 0.15"]
                    expected.append(name+"_shortcuts")
                    commands += ["shot "+name+"_shortcuts"]
                if theme == "rebel" and screen == "themes":
                    commands += ["press right", "press right", "press right", "wait 0.15", f"assertstate {lang} {theme} {screen}"]
                    selected = name + "_selected"
                    expected.append(selected)
                    commands += ["shot " + selected]
                if theme in ("xbox360metro","seriesx","ps4","ps5","aurora","metro360") and screen in ("menu","store","settings"):
                    commands += ["press right","wait 0.1","press left","wait 0.1","press down","wait 0.1","press up",f"assertstate {lang} {theme} {screen}"]
                if (theme in OPTIONAL or theme=="rebel") and screen=="menu":
                    commands += ["press b","waitdialog","wait 0.15"]
                    exit_name=name+"_exit"
                    expected.append(exit_name)
                    commands += ["shot "+exit_name,"closedialog"]
                if screen != "menu":
                    commands += ["pop"]
    commands += ["theme frame","lang pt-BR","casefixtures on","rankfixture on","wait 0.3","shot frame_top5_fixture","rankfixture off","casefixtures off"]
    expected += ["frame_top5_fixture"]
    commands += ["theme aurora","lang pt-BR","casefixtures on","rankfixture on","wait 0.3","shot aurora_top3_fixture","rankfixture off","anim 1","wait 0.3",
                 'pushjson store {"section":"games","filter":"all"}',"wait 0.4",
                 "shot aurora_3d_catalog_fixture","press right","wait 0.5",
                 "shot aurora_3d_catalog_selected_fixture","pop",
                 "pushport the-cat-lady","casefixtures portrait","wait 0.4","shot aurora_3d_details_fixture",
                 "casefixtures square","wait 0.25","shot aurora_fullbleed_square",
                 "casefixtures landscape","wait 0.25","shot aurora_fullbleed_landscape",
                 "pop","casefixtures off","anim 0"]
    expected += ["aurora_top3_fixture","aurora_3d_catalog_fixture","aurora_3d_catalog_selected_fixture","aurora_3d_details_fixture","aurora_fullbleed_square","aurora_fullbleed_landscape"]
    commands += ["theme metro360","lang pt-BR","casefixtures on","rankfixture on","wait 0.3","shot metro360_top3_fixture","rankfixture off","wait 0.3",
                 'pushjson store {"section":"games","filter":"all"}',"wait 0.4",
                 "shot metro360_3d_catalog_fixture","press right","wait 0.4","pop",
                 "casefixtures off"]
    expected += ["metro360_top3_fixture","metro360_3d_catalog_fixture"]
    commands += ["theme frame","toolcovers",'pushjson store {"section":"tools","filter":"all"}',"wait 0.3","shot frame_utilities_covers","pop"]
    expected += ["frame_utilities_covers"]
    for theme in ("forcejedi","forcesith"):
        commands += ["theme "+theme,"casefixtures on","rankfixture on","wait 0.3","shot "+theme+"_top5_fixture","rankfixture off","casefixtures off"]
        expected.append(theme+"_top5_fixture")
    for theme in (t for t in THEMES if t not in ("aurora","metro360") and t not in SYSTEM_THEMES):
        commands += ["theme "+theme,"casefixtures on",'pushjson store {"section":"games","filter":"all"}',"viewfixture coverflow","wait 0.3","assertview coverflow","shot "+theme+"_3d_catalog_fixture","viewfixture restore","pop","casefixtures off"]
        expected.append(theme+"_3d_catalog_fixture")
    commands += ["theme forcejedi"] + ["removeoptional "+id for id in OPTIONAL] + ["log QA_I18N_COMPLETE", "quit"]
    script.write_text("\n".join(commands) + "\n", encoding="utf-8")
    # The fixtures modify Lua after the repository syntax checks. Compile
    # the exact disposable files before opening any graphical window.
    for fixture in (main, conf, netdiag, dev):
        subprocess.run(["luajit","-b",str(fixture),"/dev/null"],check=True,timeout=15)
    print("[QA] disposable Lua syntax verified",flush=True)
    env = dict(os.environ, HOME=str(home), XDG_DATA_HOME=str(data),
               XDG_CONFIG_HOME=str(root / "config"), XDG_CACHE_HOME=str(root / "cache"),
               R36SBR_AUTOTEST=str(script), PORTS_QA_SIZE=SIZE,
               PORTHUB_SHOTDIR=str(OUT), R36SBR_PORTS_DIR=str(ports),
               R36SBR_DIR=str(app), ALSOFT_DRIVERS="null",
               SDL_AUDIODRIVER="dummy", LIBGL_ALWAYS_SOFTWARE="1")
    env.pop("R36SBR_WINDOWED", None)
    command=["stdbuf","-oL","-eL","love",str(src)]
    if WIDTH<HEIGHT:
        # SDL desktop fullscreen needs the EWMH window-manager handshake.
        # Bare Xvfb produced clipped portrait frames despite correct canvas pixels.
        command=["sh","-c",'''
set -eu
openbox >"$2" 2>&1 &
wm=$!
cleanup_wm() {
  kill "$wm" 2>/dev/null || true
  wait "$wm" 2>/dev/null || true
}
trap cleanup_wm EXIT
for i in $(seq 1 50); do
  if xprop -root _NET_SUPPORTING_WM_CHECK | grep -q 'window id # 0x'; then break; fi
  sleep .1
done
xprop -root _NET_SUPPORTING_WM_CHECK | grep 'window id # 0x'
echo "[QA] launching LOVE on $DISPLAY"
stdbuf -oL -eL love "$1"
''',"qa",str(src),str(root/"openbox.log")]
    # Capture directly to a file, avoiding inherited pipe descriptors from
    # X11/GL helpers. On failure retain progress and terminate this session only.
    log_path=OUT/"runtime.log"
    cmd=["xvfb-run","-a","-s",f"-screen 0 {WIDTH}x{HEIGHT}x24",*command]
    with log_path.open("w",encoding="utf-8") as output:
        proc=subprocess.Popen(cmd,env=env,cwd=root,stdout=output,stderr=subprocess.STDOUT,start_new_session=True)
        try:
            rc=proc.wait(timeout=900)
        except subprocess.TimeoutExpired:
            try:
                os.killpg(proc.pid,signal.SIGKILL)
            except ProcessLookupError:
                pass
            proc.wait(timeout=10)
            print(log_path.read_text(encoding="utf-8",errors="replace"),flush=True)
            wm_log=root/"openbox.log"
            if wm_log.exists():
                print("OPENBOX:",wm_log.read_text(encoding="utf-8",errors="replace"),flush=True)
            raise
    log=log_path.read_text(encoding="utf-8",errors="replace")
    print(log,flush=True)
    assert rc==0,rc
    assert "QA_I18N_COMPLETE" in log, "UI run did not finish"
    assert "[autotest] WIFI_SETTINGS_OK" in log, "Wi-Fi settings regression did not run"
    assert "CASE_TEXTURES_DRAWN" in log, "3D artwork path not exercised"
    for name in expected:
        assert "[autotest] shot " + name in log, name
        with Image.open(OUT / (name + ".png")) as image:
            assert image.size == (WIDTH, HEIGHT), (name, image.size)
            assert len(image.getcolors(maxcolors=2) or []) != 1, name
    check_brand_captures()
    # Regression: real on-screen pixels must be artwork near BOTH sides and
    # below the former opaque footer. The 2.1 contain renderer fails this test.
    for name, rgb in (("aurora_3d_details_fixture",(178,75,37)),
                      ("aurora_fullbleed_square",(39,107,131)),
                      ("aurora_fullbleed_landscape",(87,108,46))):
        with Image.open(OUT/(name+".png")) as raw:
            image=raw.convert("RGB")
            if WIDTH<HEIGHT:
                image=image.transpose(Image.Transpose.ROTATE_90)
            w,h=image.size
            scale=min(w/640,h/(640 if w==h else 480))
            ox=int((w-640*scale)/2)
            oy=0 if w==h else int((h-480*scale)/2)
            for lx,ly in ((48,114),(174,114),(48,226),(174,226),(53,272)):
                x,y=round(ox+lx*scale),round(oy+ly*scale)
                samples=[image.getpixel((x+dx,y+dy)) for dx in (-1,0,1) for dy in (-1,0,1)]
                assert sum(max(abs(a-b) for a,b in zip(pixel,rgb))<=20 for pixel in samples)>=5, (name,x,y,samples)
    print("PASS full-bleed on-screen pixels: portrait, square, landscape")
    for id in RETIRED:
        assert (installed/id/"theme.json").is_file(), id
    if SIZE=="720x720":
        # Require populated native region below the original 4:3 render.
        for name in expected:
            if name.endswith("_menu"):
                with Image.open(OUT/(name+".png")) as img:
                    pane=img.convert("RGB").crop((0,550,720,710))
                    assert pane.getcolors(maxcolors=12) is None, (name,"square context absent or blank")
    print(f"PASS {len(expected)} actual LÖVE captures, {SIZE}, {len(LANGS)} languages / {len(THEMES)} themes")
