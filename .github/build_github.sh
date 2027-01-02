# copy lc
[ -x ./dylibify ] || wget https://github.com/LiveContainer/dylibify/releases/download/1.0/dylibify
chmod +x dylibify
# (ldid already installed; skipped to avoid brew auto-update hang)

# move lc to working folder
mv "$archive_path.xcarchive/Products/Applications" Payload

# temporarily move sidestore support framrwork to tmp before zip
mkdir tmp
mv Payload/LiveContainer.app/Frameworks/SideStoreSupport.framework ./tmp

zip -r "$scheme.ipa" "Payload" -x "._*" -x ".DS_Store" -x "__MACOSX"

mv ./tmp/SideStoreSupport.framework Payload/LiveContainer.app/Frameworks

# put sidestore related keys into Info.plist and settings bundle
/usr/libexec/PlistBuddy -c 'Add :ALTAppGroups array' ./Payload/LiveContainer.app/Info.plist
/usr/libexec/PlistBuddy -c 'Add :ALTAppGroups: string group.com.SideStore.SideStore' ./Payload/LiveContainer.app/Info.plist

/usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:1 dict" ./Payload/LiveContainer.app/Info.plist
/usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:1:CFBundleURLName string com.kdt.livecontainer.sidestoreurlscheme" ./Payload/LiveContainer.app/Info.plist
/usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:1:CFBundleURLSchemes array" ./Payload/LiveContainer.app/Info.plist
/usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:1:CFBundleURLSchemes:0 string sidestore" ./Payload/LiveContainer.app/Info.plist
/usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:2 dict" ./Payload/LiveContainer.app/Info.plist
/usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:2:CFBundleURLName string com.kdt.livecontainer.sidestorebackupurlscheme" ./Payload/LiveContainer.app/Info.plist
/usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:2:CFBundleURLSchemes array" ./Payload/LiveContainer.app/Info.plist
/usr/libexec/PlistBuddy -c "Add :CFBundleURLTypes:2:CFBundleURLSchemes:0 string sidestore-com.kdt.livecontainer" ./Payload/LiveContainer.app/Info.plist

/usr/libexec/PlistBuddy -c "Add :INIntentsSupported array" ./Payload/LiveContainer.app/Info.plist
/usr/libexec/PlistBuddy -c "Add :INIntentsSupported:0 string RefreshAllIntent" ./Payload/LiveContainer.app/Info.plist
/usr/libexec/PlistBuddy -c "Add :INIntentsSupported:1 string ViewAppIntent" ./Payload/LiveContainer.app/Info.plist
/usr/libexec/PlistBuddy -c "Add :NSUserActivityTypes array" ./Payload/LiveContainer.app/Info.plist
/usr/libexec/PlistBuddy -c "Add :NSUserActivityTypes:0 string RefreshAllIntent" ./Payload/LiveContainer.app/Info.plist
/usr/libexec/PlistBuddy -c "Add :NSUserActivityTypes:1 string ViewAppIntent" ./Payload/LiveContainer.app/Info.plist

/usr/libexec/PlistBuddy -c "Add :PreferenceSpecifiers:3:Type string PSToggleSwitchSpecifier" ./Payload/LiveContainer.app/Settings.bundle/Root.plist
/usr/libexec/PlistBuddy -c "Add :PreferenceSpecifiers:3:Title string Open SideStore" ./Payload/LiveContainer.app/Settings.bundle/Root.plist
/usr/libexec/PlistBuddy -c "Add :PreferenceSpecifiers:3:Key string LCOpenSideStore" ./Payload/LiveContainer.app/Settings.bundle/Root.plist
/usr/libexec/PlistBuddy -c "Add :PreferenceSpecifiers:3:DefaultValue bool false" ./Payload/LiveContainer.app/Settings.bundle/Root.plist

# use locally-built SideStore.ipa (heartbeat patch)
cd tmp
# fetch SideStore.ipa (override SIDESTORE_IPA_URL in CI; defaults to our fork's nightly release)
# Local paths are accepted so build-all.sh can embed the freshly built SideStore.ipa.
: "${SIDESTORE_IPA_URL:=https://github.com/ifeelok/SideStore/releases/download/nightly/SideStore.ipa}"
case "$SIDESTORE_IPA_URL" in
  http://*|https://*) wget "$SIDESTORE_IPA_URL" -O SideStore.ipa ;;
  file://*)           cp "${SIDESTORE_IPA_URL#file://}" SideStore.ipa ;;
  *)                  cp "$SIDESTORE_IPA_URL" SideStore.ipa ;;
esac

# fork: 取回来的 SideStore.ipa 必须先自检再用。被截断的下载（CI 超时 / 网络抖动 /
# wget 只写了半截）以前会一路往下走：unzip 失败但脚本没有 set -e，于是
# mv SideStore.app 静默跳过，最后打出一个只有 LC 的"假二合一"（3MB 而不是 33MB），
# 装上就是少 SideStore。这里直接失败，别把残包发出去。
if [ ! -s SideStore.ipa ]; then
  echo "FAIL: SideStore.ipa 取不到或为空（SIDESTORE_IPA_URL=$SIDESTORE_IPA_URL）"
  exit 1
fi
if ! unzip -tqq SideStore.ipa >/dev/null 2>&1; then
  echo "FAIL: SideStore.ipa 不是完整 zip（下载被截断？大小 $(wc -c < SideStore.ipa) 字节）"
  exit 1
fi
if [ "$(wc -c < SideStore.ipa)" -lt 1000000 ]; then
  echo "FAIL: SideStore.ipa 只有 $(wc -c < SideStore.ipa) 字节，不像正常产物"
  exit 1
fi
if [ -n "${SIDESTORE_IPA_SHA256:-}" ]; then
  _got=$(shasum -a 256 SideStore.ipa | awk '{print $1}')
  if [ "$_got" != "$SIDESTORE_IPA_SHA256" ]; then
    echo "FAIL: SideStore.ipa SHA-256 不符（期望 $SIDESTORE_IPA_SHA256，实际 $_got）"
    exit 1
  fi
  echo "OK: SideStore.ipa SHA-256 匹配"
fi
echo "OK: SideStore.ipa 可用（$(wc -c < SideStore.ipa) 字节）"

unzip SideStore.ipa
cd ..

# SideStore
mv ./tmp/Payload/SideStore.app ./Payload/LiveContainer.app/Frameworks/SideStoreApp.framework
./dylibify ./Payload/LiveContainer.app/Frameworks/SideStoreApp.framework/SideStore ./Payload/LiveContainer.app/Frameworks/SideStoreApp.framework/SideStore.dylib
rm ./Payload/LiveContainer.app/Frameworks/SideStoreApp.framework/SideStore
mv ./Payload/LiveContainer.app/Frameworks/SideStoreApp.framework/SideStore.dylib ./Payload/LiveContainer.app/Frameworks/SideStoreApp.framework/SideStore
ldid -S"" ./Payload/LiveContainer.app/Frameworks/SideStoreApp.framework/SideStore
cp ./.github/sidelc/LCAppInfo.plist ./Payload/LiveContainer.app/Frameworks/SideStoreApp.framework/

# copy intents
cp ./Payload/LiveContainer.app/Frameworks/SideStoreApp.framework/Intents.intentdefinition ./Payload/LiveContainer.app/
cp ./Payload/LiveContainer.app/Frameworks/SideStoreApp.framework/ViewApp.intentdefinition ./Payload/LiveContainer.app/
cp -r ./Payload/LiveContainer.app/Frameworks/SideStoreApp.framework/Metadata.appintents ./Payload/LiveContainer.app/Metadata.appintents
sed -i '' 's/9SideStore20RefreshAllAppsIntentV/16SideStoreSupport20RefreshAllAppsIntentV/g' ./Payload/LiveContainer.app/Metadata.appintents/extract.actionsdata
sed -i '' 's/9SideStore26RefreshAllAppsWidgetIntentV/16SideStoreSupport26RefreshAllAppsWidgetIntentV/g' ./Payload/LiveContainer.app/Metadata.appintents/extract.actionsdata

# AltWidgetExtension
mv ./Payload/LiveContainer.app/Frameworks/SideStoreApp.framework/PlugIns/AltWidgetExtension.appex ./Payload/LiveContainer.app/PlugIns/LiveWidgetExtension.appex
/usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier com.kdt.livecontainer.LiveWidget"  ./Payload/LiveContainer.app/PlugIns/LiveWidgetExtension.appex/Info.plist
/usr/libexec/PlistBuddy -c "Set :CFBundleExecutable LiveWidgetExtension"  ./Payload/LiveContainer.app/PlugIns/LiveWidgetExtension.appex/Info.plist
mv ./Payload/LiveContainer.app/PlugIns/LiveWidgetExtension.appex/AltWidgetExtension ./Payload/LiveContainer.app/PlugIns/LiveWidgetExtension.appex/LiveWidgetExtension

# Sign
rm -r .zsign_cache
find payloadlc/Payload -type d -name "_CodeSignature" -exec rm -r {} +

ldid -S.github/sidelc/LiveWidgetExtension_adhoc.xml ./Payload/LiveContainer.app/PlugIns/LiveWidgetExtension.appex/LiveWidgetExtension

# package
zip -r "$scheme+SideStore.ipa" "Payload" -x "._*" -x ".DS_Store" -x "__MACOSX"

# ---------------------------------------------------------------------------
# fork: 出包自校验。
# 主程序的 entitlements 来自 CODE_SIGN_ENTITLEMENTS=entitlements.xml；只要打包时
# 多加了 CODE_SIGNING_ALLOWED=NO（或任何让 Xcode 不产签名的改动），entitlements
# 就整个不落地：包照样装得上，一打开就 "App Group container inaccessible"。
# 这种包不该靠人肉试出来，所以在这里直接失败。
# ---------------------------------------------------------------------------
verify_entitlements() {
  _ipa="$1"
  if [ ! -f "$_ipa" ]; then
    echo "FAIL: 产物不存在 $_ipa"
    exit 1
  fi
  if ! command -v codesign >/dev/null 2>&1; then
    echo "WARN: 本机没有 codesign，跳过 entitlements 校验"
    return 0
  fi

  _tmp=$(mktemp -d)
  if ! unzip -q -o "$_ipa" "Payload/$scheme.app/LiveContainer" -d "$_tmp"; then
    echo "FAIL: $_ipa 里找不到 Payload/$scheme.app/LiveContainer"
    exit 1
  fi

  _ent=$(codesign -d --entitlements :- "$_tmp/Payload/$scheme.app/LiveContainer" 2>/dev/null)
  case "$_ent" in
    *group.com.SideStore.SideStore*) ;;
    *)
      echo "FAIL: $_ipa 的主程序缺少 com.apple.security.application-groups(group.com.SideStore.SideStore)"
      echo "      -> 装上就打不开（App Group container inaccessible）。检查是否误用 CODE_SIGNING_ALLOWED=NO"
      exit 1
      ;;
  esac
  case "$_ent" in
    *get-task-allow*) ;;
    *)
      echo "FAIL: $_ipa 的主程序缺少 get-task-allow（LC 注入与重签流程需要）"
      exit 1
      ;;
  esac

  rm -rf "$_tmp"
  echo "OK: $_ipa — entitlements(app group / get-task-allow) 校验通过"
}

# 只有二合一才有的东西（纯 LiveContainer.ipa 打这些还没并进来）
verify_sidestore_contents() {
  _ipa="$1"
  for _need in "SideStoreApp.framework/SideStore" "SideStoreApp.framework/LCAppInfo.plist" \
               "LiveWidgetExtension.appex/LiveWidgetExtension" "SideStoreSupport.framework" "SideBackup.ipa"; do
    if ! unzip -l "$_ipa" | grep -q "$_need"; then
      echo "FAIL: $_ipa 缺少 $_need"
      exit 1
    fi
  done
  if ! unzip -p "$_ipa" "Payload/$scheme.app/Info.plist" | plutil -extract ALTAppGroups raw - >/dev/null 2>&1; then
    echo "FAIL: $_ipa 的 Info.plist 没有 ALTAppGroups"
    exit 1
  fi
  echo "OK: $_ipa — 二合一结构校验通过（SideStore 主体 / widget / app group 声明齐全）"
}

verify_entitlements "$scheme.ipa"
verify_entitlements "$scheme+SideStore.ipa"
verify_sidestore_contents "$scheme+SideStore.ipa"
