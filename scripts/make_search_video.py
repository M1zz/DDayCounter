#!/usr/bin/env python3
"""스토어 영상 둘: 화면 녹화(record_search_demo.sh)로 앱 미리보기 영상과 검색 결과 영상을 만든다.

사용법: python3 scripts/make_search_video.py [스토어 로케일 ...]     (없으면 전부)

  docs/screenshots/preview/<로케일>/app-preview.mp4   886x1920. 스크린샷 맨 앞에서 재생된다(15~30초)
  docs/screenshots/creative/<로케일>/search.mp4       3840x2560. 검색 결과에 뜬다

- 검색 결과의 글 · 바탕 · 기기 그림은 search.png 와 똑같다(같은 스크립트로 그린다). 폰 화면만 움직인다.
- 소리 없이 반복 재생된다. 무음 트랙과 bt709 색 태그는 App Store Connect 처리 실패를 막는다.
"""
import importlib.util, pathlib, re, struct, subprocess, sys, tempfile, urllib.parse

ROOT = pathlib.Path(__file__).resolve().parent.parent
PREVIEW = ROOT / "docs" / "screenshots" / "preview"
CREATIVE = ROOT / "docs" / "screenshots" / "creative"

spec = importlib.util.spec_from_file_location("creative", ROOT / "scripts" / "make_creative_assets.py")
mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)

BEZEL = 46      # .phone 의 border 6 + padding 40
RADIUS = 152    # .phone img 의 border-radius


def app_lang(locale):
    """스토어 로케일 폴더 → make_creative_assets 의 언어 키"""
    return next((k for k in mod.SEARCH if mod.STORE.get(k, k) == locale), None)


ENCODE = ["-c:v", "libx264", "-preset", "medium", "-crf", "20", "-profile:v", "high", "-r", "30",
          "-color_primaries", "bt709", "-color_trc", "bt709", "-colorspace", "bt709",
          "-c:a", "aac", "-b:a", "64k", "-movflags", "+faststart"]
BT709 = "setparams=color_primaries=bt709:color_trc=bt709:colorspace=bt709"


def make_preview(locale, video):
    # 끝의 첫 화면을 조금 늘려 애플 하한(15초)에 걸리지 않게 한다
    out = PREVIEW / locale / "app-preview.mp4"
    out.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(video), "-f", "lavfi", "-i", "anullsrc=r=44100:cl=stereo",
                    "-vf", f"tpad=stop_mode=clone:stop_duration=0.6,scale=886:1920:force_original_aspect_ratio=increase:flags=lanczos,crop=886:1920,setsar=1,format=yuv420p,{BT709}",
                    "-map", "0:v", "-map", "1:a", "-shortest", *ENCODE, str(out)], check=True)
    print(f"made {out.relative_to(ROOT)}")


def png_size(path):
    with open(path, "rb") as f:
        head = f.read(24)
    return struct.unpack(">II", head[16:24])


def screen_rect(html):
    m = re.search(r'class="phone" style="left:(-?\d+)px;top:(-?\d+)px;width:(\d+)px;[^"]*"><img src="([^"]+)"', html)
    if not m:
        raise SystemExit("검색 결과 그림에서 폰을 못 찾았다")
    left, top, width, src = int(m[1]), int(m[2]), int(m[3]), m[4]
    w = width - 2 * BEZEL
    iw, ih = png_size(urllib.parse.unquote(urllib.parse.urlparse(src).path))
    h = round(w * ih / iw)
    return left + BEZEL, top + BEZEL, w - w % 2, h - h % 2


def make(locale):
    lang = app_lang(locale)
    if not lang:
        return False
    video = mod.raw(lang) / "demo.mp4"
    if not video.exists():
        return False
    make_preview(locale, video)
    tmp = pathlib.Path(tempfile.mkdtemp(prefix="search-video-"))
    x, y, w, h = screen_rect(mod.search_html(lang))
    # 바탕: search.png 를 같은 스크립트로 새로 그린다(지금 레포의 그림과 같다)
    mod.OUT = tmp
    mod.render(lang, "search")
    bg = next(tmp.rglob("search.png"))
    # 둥근 화면 모양
    mask = tmp / "mask.png"
    r = RADIUS
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "lavfi", "-i", f"color=white:s={w}x{h}", "-frames:v", "1",
                    "-vf", f"format=gray,geq=lum='if(gt(abs(X-{w}/2+0.5),{w}/2-{r})*gt(abs(Y-{h}/2+0.5),{h}/2-{r}),"
                           f"255*clip({r}+0.5-hypot(abs(X-{w}/2+0.5)-({w}/2-{r}),abs(Y-{h}/2+0.5)-({h}/2-{r})),0,1),255)'",
                    str(mask)], check=True)
    out = CREATIVE / locale / "search.mp4"
    # 그림 입력은 끝이 없으니 녹화 길이로 자른다
    seconds = subprocess.run(["ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries", "format=duration",
                              "-of", "csv=p=0", str(video)], capture_output=True, text=True, check=True).stdout.strip()
    subprocess.run([
        "ffmpeg", "-v", "error", "-y",
        "-loop", "1", "-i", str(bg), "-i", str(video), "-loop", "1", "-i", str(mask),
        "-f", "lavfi", "-i", "anullsrc=r=44100:cl=stereo",
        "-filter_complex",
        f"[1:v]fps=30,scale={w}:{h}:flags=lanczos,format=yuva420p[v];[2:v]format=gray[m];"
        f"[v][m]alphamerge[s];[0:v][s]overlay={x}:{y}:shortest=1,format=yuv420p,"
        f"{BT709}[out]",
        "-map", "[out]", "-map", "3:a", "-t", seconds,
        *ENCODE, str(out)], check=True)
    print(f"made {out.relative_to(ROOT)}  ← {video.relative_to(ROOT)}")
    return True


if __name__ == "__main__":
    locales = sys.argv[1:] or sorted(p.name for p in CREATIVE.iterdir() if p.is_dir())
    made = [l for l in locales if make(l)]
    print(f"{len(made)}개 언어: {' '.join(made)}")
