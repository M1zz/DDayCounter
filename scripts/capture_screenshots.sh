#!/bin/zsh
# 스토어 스크린샷 원본 캡처 — docs/screenshots/raw/ (아이폰 6.9" 1320×2868) · raw/ipad/ (아이패드 13" 2064×2752).
# 찍은 뒤: python3 scripts/make_marketing_screenshots.py && python3 scripts/make_creative_assets.py
#
# 사용법: zsh scripts/capture_screenshots.sh iphone|ipad <시뮬레이터 UDID> [ko|en-US]
#   - 언어를 주면 그 언어로 띄워 raw/<언어>/ 에 찍는다(ko 는 예전처럼 raw/). 시뮬레이터 언어는 바꾸지 않는다.
#   - Debug 빌드가 build/dd/Build/Products/Debug-iphonesimulator/DDayCounter.app 에 있어야 한다
#     (-ScreenshotSeed · -ScreenshotCard · -ScreenshotEditor · -ScreenshotOnboarding 은 DEBUG 전용).
#   - 기본 화면을 찍는다. 앱을 지우고 새로 설치해 App Group 에 남은 값(design.new 등)을 비운다.
set -u
cd "$(dirname "$0")/.."

KIND=$1; DEV=$2; LOC=${3:-ko}
APP=${APP:-build/dd/Build/Products/Debug-iphonesimulator/DDayCounter.app}
BUNDLE=com.leeo.DDayCounter
BASE=docs/screenshots/raw
LANGS="(ko)"; LOCALE=ko_KR
if [[ $LOC != ko ]]; then BASE=$BASE/$LOC; LANGS="(en)"; LOCALE=en_US; fi
if [[ $KIND == ipad ]]; then
  OUT=$BASE/ipad
  SCENES=(01-list 02-card 03-editor 04-onboarding)
else
  OUT=$BASE
  SCENES=(01-list 02-card 03-editor 04-onboarding 05-list-dark)
fi
mkdir -p $OUT

t() { perl -e 'alarm shift; exec @ARGV' "$@"; }   # 시뮬레이터가 멈추면 기다리지 않는다

t 120 xcrun simctl boot $DEV 2>/dev/null
t 300 xcrun simctl bootstatus $DEV -b >/dev/null
t 60 xcrun simctl status_bar $DEV override --time 9:41 --dataNetwork wifi --wifiMode active --wifiBars 3 \
  --cellularMode active --cellularBars 4 --batteryState charged --batteryLevel 100 >/dev/null 2>&1
t 60 xcrun simctl uninstall $DEV $BUNDLE 2>/dev/null
t 300 xcrun simctl install $DEV $APP || { echo "설치 실패"; exit 1; }

for scene in $SCENES; do
  args=(-ScreenshotSeed)
  look=light
  case $scene in
    02-card) args+=(-ScreenshotCard) ;;
    03-editor) args+=(-ScreenshotEditor) ;;
    04-onboarding) args+=(-ScreenshotOnboarding) ;;
    05-list-dark) look=dark ;;
  esac
  t 30 xcrun simctl ui $DEV appearance $look
  t 180 xcrun simctl launch --terminate-running-process $DEV $BUNDLE $args \
    -AppleLanguages "$LANGS" -AppleLocale $LOCALE >/dev/null 2>&1
  sleep 6
  rm -f $OUT/$scene.png   # simctl 은 예전에 찍은 파일을 덮어쓰지 못한다 — 남으면 옛 화면이 그대로 쓰인다
  t 90 xcrun simctl io $DEV screenshot $OUT/$scene.png >/dev/null 2>&1 && echo "  $OUT/$scene.png" || echo "  ✗ $scene"
done
t 30 xcrun simctl ui $DEV appearance light
t 30 xcrun simctl terminate $DEV $BUNDLE 2>/dev/null
