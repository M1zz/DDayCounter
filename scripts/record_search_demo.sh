#!/bin/zsh
# 미리보기 · 검색 결과 영상에 넣을 화면 녹화 → docs/screenshots/raw/demo.mp4 (ko) · raw/en-US/demo.mp4
# 다음: python3 scripts/make_search_video.py
# 사용법: zsh scripts/record_search_demo.sh <아이폰 6.9" 시뮬레이터 UDID> [derivedData 폴더]
set -eu
cd "$(dirname "$0")/.."
DEV=$1; DD=${2:-build/dd}; TMP=$(mktemp -d)
RUN=(-project DDayCounter.xcodeproj -scheme DDayCounterUITests -derivedDataPath $DD -destination id=$DEV -only-testing:DDayCounterUITests/SearchVideoTests)

xcodebuild build-for-testing $RUN > $TMP/build.log 2>&1 || { grep error: $TMP/build.log; exit 1; }
xcrun simctl boot $DEV 2>/dev/null || true
xcrun simctl bootstatus $DEV -b >/dev/null
xcrun simctl ui $DEV appearance light
xcrun simctl status_bar $DEV override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
  --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100

xcrun simctl io $DEV recordVideo --codec h264 --force $TMP/all.mov 2> $TMP/rec.log &
REC=$!
OK=0; TEST_RUNNER_SEARCH_VIDEO=1 xcodebuild test-without-building $RUN > $TMP/test.log 2>&1 || OK=$?
kill -INT $REC; wait $REC || true
[[ $OK == 0 ]] || { grep error: $TMP/test.log; exit 1; }

python3 - $TMP/all.mov <<'PY'
# 녹화 시각은 몇 초씩 어긋난다. 그래서 화면을 본다 — 카드 화면에만 아래에 짙은 '보내기' 단추가 있다.
import subprocess, sys
W, H, FPS, HOME = 132, 286, 15, 2.4
raw = subprocess.run(["ffmpeg", "-v", "error", "-i", sys.argv[1], "-vf", f"fps={FPS},scale={W}:{H}",
                      "-f", "rawvideo", "-pix_fmt", "gray", "-"], capture_output=True, check=True).stdout
at = lambda n: raw[n * W * H + int(H * .92) * W + int(W * .15)] < 45
frames = [at(n) for n in range(len(raw) // (W * H))]
cards, n = [], 0
while n < len(frames):
    m = n
    while m < len(frames) and frames[m]: m += 1
    if m - n > 5 * FPS: cards.append((n / FPS, m / FPS))
    n = max(m, n + 1)
assert len(cards) == 2, f"카드 화면이 둘이어야 한다: {cards}"
# 시험은 이름순으로 돈다: testEnglish, testKorean
for (a, b), out in zip(cards, ["docs/screenshots/raw/en-US/demo.mp4", "docs/screenshots/raw/demo.mp4"]):
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", sys.argv[1], "-vf",
                    f"fps=30,trim={a - HOME}:{b + HOME},setpts=PTS-STARTPTS", "-an",
                    "-c:v", "libx264", "-crf", "16", "-pix_fmt", "yuv420p", out], check=True)
    print(f"{out}  {b - a + 2 * HOME:.1f}초")
PY
rm -rf $TMP
