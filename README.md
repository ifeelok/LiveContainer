> # ⚠️ 本仓库是个人 Fork（LiveContainer + SideStore 二合一 · 免回环续签）
>
> 这是官方 LiveContainer 的**个人 fork**，把 **SideStore 内置成二合一 ipa**，并实现了一套**免电脑常驻、免回环 VPN 的 Apple ID 续签/安装**方案：全程**不占用 iOS 唯一的系统 VPN/tunnel 通道**，可与各类代理、抓包等工具共存。默认分支：**`heartbeat-patch`**。
>
> **本 fork 相对上游的改动（分布在多个 fork）**
> - **SideStore**（`ifeelok/SideStore`）：`self-direct 本机直连`（自动探测 en0/热点 IPv4 拼 `::ffff:<IP>` 作 lockdown endpoint，免手填、换网自动跟随）+ **探活回退**（按 en0→bridge100 逐个 lo0 TCP 探活、坏接口自动跳过、带缓存）+ **回前台/拨开关即时重扫**（免手点 Confirm）+ 健康检查接受 bridge 接口。
> - **minimuxer**（`ifeelok/minimuxer`）：**心跳补丁**（`HeartbeatService`，防 iOS 26.4+ peer 检查/空闲掐断直连会话）；心跳节拍改为**跟随设备回传的 Interval**（夹在 1–60 秒，Marco 超时 = Interval+5；此前同一个数字 1000 既当 1 秒轮询、又当 1000 秒超时，还会把设备的 10 原样当超时用→自撞超时+每秒重连），并**折叠周期日志**（原来每次心跳打 5 行，日志里找不到有用的行）。`IDevice` 依赖指向 fork 的 lo0 版 xcframework release。
> - **SideSign**（`ifeelok/SideSign`，`fix-login-headers`）：登录的三处真因——① 出厂 client info 拼成 `<macOS;…>`，Apple 的 GSA 边缘自 2026-11-20 起对这种写法**一律 HTTP 503**（登录第一步就死），改成 `Mac OS X` 写法的当前 Mac；② 新身份没有 serial → **-29004**，按 SideInstaller 2.7.3 / iLoader 2.4.7 在 provision 阶段带 `C02000000000`；③ GrandSlam 缺 app identity → **-20970**。
> - **SideStore** 补充：serial / client info 必须与 adi.pb **成对**。旧身份是「serial=0 + `<macOS;` 那台 Mac」做出来的，只往登录请求里塞新 serial 会被 Apple 判为「换设备登录」→ -22410/-29004。现在 Keychain 记 `adiDescriptor`，描述不符就丢弃旧身份、当场重新 provision（三家参考实现都是这个做法）。
> - **SideStore** 名额：iOS 27 上 **Disable 3 App Limit** 开关原本三重不可用——启动时 `registerDefaults` 强制写回 false、设置里那行不显示也拨不动（判据要求 MacDirtyCow 可用 / SparseRestore 未修补）、登录时一个 XOR 条件还会把拨好的值覆盖掉。本 fork 解锁并统一成「**关 = 3 / 开 = 10**」（10 = 服务端 `Team.maximumFreeAppIDs`，带扩展的 App 按 `1+扩展数` 计 App ID）。同时把「被排除在续签外」变可见：App 详情多一行 `Not refreshed`，日志多一行 `INACTIVE <bundleID> used N/limit …`。**前提**：设备端 3 个名额要靠 lara-f2 删掉 installd 写的 `com.apple.installd.validatedByFreeProfile` xattr 才真的解除；装在 LiveContainer 容器里的 guest 本来就不占名额、也不占 App ID。
> - **旧版本（没装上面这版）的手动绕法**（已实测可登录）：设置 → User Customizations → Anisette Client Configuration：Client Info 填 `<MacBookPro18,3> <Mac OS X;26.6;25F84> <com.apple.AuthKit/1 (com.apple.akd/1.0)>`、User Agent 填 `AuthKit/1 (Macintosh; OS X 26.6) (com.apple.akd/1.0)`、Serial 填 `C02000000000` → **Save Overrides** → **Reset adi.pb**（Keep header customizations 勾上）→ 重新登录。
> - **idevice**（`ifeelok/idevice`，`lo0-hotspot`）：`TcpProvider::connect` 加 **`IPV6_BOUND_IF=lo0` + 源绑 `::ffff:<IP>:0`** → 让**个人热点(bridge100)**也能免 VPN 直连（纯蜂窝 pdp 是 point-to-point，不行）。
> - **LiveContainer**（本仓库）：`build_github.sh` 通过 `SIDESTORE_IPA_URL` 拉上述 SideStore.ipa 合成二合一；已同步上游（含 add-on 管理 / multi-LC / 网格视图等）。
>
> **产物**：Releases → tag **`nightly`** → `LiveContainer+SideStore.ipa`（含以上全部）。
>
> **怎么编**：本机 `bash build-all.sh`；或 GitHub Actions（`build.yml`，需账号有 macOS 机时；SideStore 侧需 `macos-26` runner 提供 iOS 26.4 SDK）。**LC 侧的 `xcodebuild archive` 不要加 `CODE_SIGNING_ALLOWED=NO`** —— 主程序 entitlements 由 `entitlements.xml` 提供，不产签名就等于没有 app group，包能装但一开就报 "App Group container inaccessible"。`build_github.sh` 末尾已加自校验（entitlements + 二合一结构），不通过直接 fail。
>
> **免责**：这是个人维护的 fork，非官方 LiveContainer；请自行评估信任与数据风险（下方官方 CAUTION 同样适用）。上游项目与版权归属其作者。

---

<div align="center">
   <img width="217" height="217" src="./screenshots/livecontainer_icon.png" alt="Logo">
</div>
   

<div align="center">
  <h1><b>LiveContainer</b></h1>
  <p><i>An app launcher that runs iOS apps without actually installing them! </i></p>
</div>
<h6 align="center">

Crowdin Project: [![Crowdin](https://badges.crowdin.net/livecontainer/localized.svg)](https://crowdin.com/project/livecontainer) &nbsp;| &nbsp; Documentation:[livecontainer.github.io](https://livecontainer.github.io/docs/intro)

# LiveContainer

- LiveContainer is an app launcher (not emulator or hypervisor) that allows you to run iOS apps inside it.
- Allows you to install unlimited apps (3 app/10 app id free developer account limit does not apply here) with only one app & app id. You can also have multiple versions of an app installed with multiple data containers.
- (Below iOS 26) When JIT is available, codesign is entirely bypassed, no need to sign your apps before installing. Otherwise, your app will be signed with the same certificate used by LiveContainer.

> [!CAUTION]
> **Important Notice Regarding Third-Party Builds of LiveContainer**
>
> We have recently noticed the appearance of certain closed-source third-party builds of LiveContainer. Please be aware that all your apps are installed within LiveContainer, which means these third-party builds **have full access to your data, including sensitive information such as keychain items and login credentials**. 
> 
> Furthermore, please note that we do not provide any support for issues of these third-party builds.


# Installation
**LiveContainer comes with a standalone version and a version with built-in SideStore. [Please read the install guide here](https://livecontainer.github.io/docs/installation)**

If you encounter any issue please [read our FAQ here](https://livecontainer.github.io/docs/faq)

### Standalone 
<table>
<tr>
<td>
Stable
</td>
<td>
<a href="https://stikstore.app/altdirect/?url=https://github.com/LiveContainer/LiveContainer/releases/download/1.0/apps.json&exclude=livecontainer" target="_blank">
   <img src="https://raw.githubusercontent.com/StikStore/altdirect/refs/heads/main/assets/png/AltSource_Blue.png" alt="Add AltSource" width="200"/>
</a>
</td>
<td>
<a href="https://github.com/LiveContainer/LiveContainer/releases/latest/download/LiveContainer.ipa" target="_blank">
   <img src="https://raw.githubusercontent.com/StikStore/altdirect/refs/heads/main/assets/png/Download_Blue.png" alt="Download .ipa" width="200"/>
</a>
</td>
</tr>
<tr>
<td>
Nightly
</td>
<td>
<a href="https://stikstore.app/altdirect/?url=https://github.com/LiveContainer/LiveContainer/releases/download/nightly/apps_nightly.json&exclude=livecontainer" target="_blank">
   <img src="https://raw.githubusercontent.com/StikStore/altdirect/refs/heads/main/assets/png/AltSource_Blue.png" alt="Add AltSource" width="200"/>
</a>
</td>
<td>
<a href="https://github.com/LiveContainer/LiveContainer/releases/download/nightly/LiveContainer.ipa" target="_blank">
   <img src="https://raw.githubusercontent.com/StikStore/altdirect/refs/heads/main/assets/png/Download_Blue.png" alt="Download .ipa" width="200"/>
</a>
</td>
</tr>
</table>

### LiveContainer+SideStore
|Stable|Nightly|
|:-:|:-:|
|<a href="https://github.com/LiveContainer/LiveContainer/releases/latest/download/LiveContainer+SideStore.ipa" target="_blank"><img src="https://raw.githubusercontent.com/StikStore/altdirect/refs/heads/main/assets/png/Download_Blue.png" alt="Download .ipa" width="200" /></a>|<a href="https://github.com/LiveContainer/LiveContainer/releases/download/nightly/LiveContainer+SideStore.ipa" target="_blank"><img src="https://raw.githubusercontent.com/StikStore/altdirect/refs/heads/main/assets/png/Download_Blue.png" alt="Download .ipa" width="200" /></a>|


## Requirements

- iOS/iPadOS 15+
   + Multitasking requires iOS/iPadOS 16.0+
- AltStore 2.0+ / SideStore 0.6.0+


# Features & Guides

### Installing Apps
- Open LiveContainer, tap the plus icon in the upper right hand corner and select IPA files to install.
- Choose the app you want to open in the next launch.
- You can long-press the app to manage it.

### [Add Apps to Home Screen](https://livecontainer.github.io/docs/guides/add-to-home-screen)

### [Multiple LiveContainers](https://livecontainer.github.io/docs/guides/multiple-livecontainers)
Using multiple LiveContainers allows you to run multiples different apps simultaneously, with *almost* seamless data transfer between the LiveContainers.

### [Multitasking](https://livecontainer.github.io/docs/guides/multitask)
You can now launch multiple apps simultaneously in in-app virtual windows. These windows can be resized, scaled, and even displayed using the native Picture-in-Picture (PiP) feature. On iPads, apps can run in native window mode, displaying each app in a separate system window. And if you wish, you can choose to run apps in multitasking mode by default in settings.

To use multitasking, hold its banner and tap **"Multitask"**. You can also make Multitask the default launch mode in settings.

>[!Note]
>1. To use multitasking, ensure you select **"Keep App Extensions"** when installing via SideStore/AltStore.  
>2. If you want to enable JIT for multitasked apps, you’ll need a JIT enabler that supports attaching by PID. (StikDebug)

### [JIT Support](https://livecontainer.github.io/docs/guides/jit-support)
### [Installing external tweaks](https://livecontainer.github.io/docs/guides/tweaks)
### [Multiple Containers/External Containers](https://livecontainer.github.io/docs/guides/containers-and-external-data)
### [Hiding Apps](https://livecontainer.github.io/docs/guides/lock-app)

### Fix File Picker & Local Notification
Some apps may experience issues with their file pickers or not be able to apply for notification permission in LiveContainer. To resolve this, enable "Fix File Picker" & "Fix Local Notifications" accordingly in the app-specific settings.

### "Open In App" Support
- You can simply share a URL or a file to app simply by using iOS's native share sheet. In share sheet, select LiveContainer, and LiveContainer will ask you which app you'd like to open that URL/file in.
- What's more, you also can tap the link icon in the top-right corner of the "Apps" tab and input the URL. LiveContainer will detect the appropriate app and ask if you want to launch it.

## Compatibility
Unfortunately, not all apps work in LiveContainer, so we have a [compatibility list](https://github.com/LiveContainer/LiveContainer/labels/compatibility) to tell if there is apps that have issues. If they aren't on this list, then it's likely going run. However, if it doesn't work, please make an [issue](https://github.com/LiveContainer/LiveContainer/issues/new/choose) about it.

## Building
Open Xcode, edit `DEVELOPMENT_TEAM[config=Debug]` in `xcconfigs/Global.xcconfig` to your team id and compile.

## Project structure
### Main executable
- Core of LiveContainer
- Contains the logic of setting up guest environment and loading guest app.
- If no app is selected, it loads LiveContainerSwiftUI.

### LiveContainerSwiftUI
- SwiftUI rewrite of LiveContainerUI (by @hugeBlack)
- Language file `Localizable.xcstrings` is in here for multilingual support. To help us translate LiveContainer, please visit [our crowdin project](https://crowdin.com/project/livecontainer)

### MultitaskSupport
- Contains the implementation of multitasking feature.
- Based on [FrontBoardAppLauncher](https://github.com/khanhduytran0/FrontBoardAppLauncher)

### SideStore
- Supporting code for SideStore's app refreshing integration

### TweakLoader
- A simple tweak injector, which loads CydiaSubstrate and loads tweaks.
- Injected to every app you install in LiveContainer.

### codesign
- Uses Apple's Security.framework to sign apps and tweaks on-device.

## How does it work?

### Patching guest executable
- Patch `__PAGEZERO` segment:
  + Change `vmaddr` to `0xFFFFC000` (`0x100000000 - 0x4000`)
  + Change `vmsize` to `0x4000`
- Change `MH_EXECUTE` to `MH_DYLIB`.
- Inject a load command to load `TweakLoader.dylib`

### Patching `@executable_path`
- Hook `dyld4::APIs::_NSGetExecutablePath`
- Call `_NSGetExecutablePath`
- Replace `config.process.mainExecutablePath`
  - Calculate address of `config.process.mainExecutablePath` using `dyld4::APIs` instance (passed as first parameter)
  - Use `builtin_vm_protect` or TPRO unlock to make it writable
  - Replace the address with one we have control of
- Put the original `dyld4::APIs::_NSGetExecutablePath` back

> Old Method
>- Call `_NSGetExecutablePath` with an invalid buffer pointer input -> SIGSEGV
>- Do some [magic stuff](https://github.com/khanhduytran0/LiveContainer/blob/5ef1e6a/main.m#L74-L115) to overwrite the contents of executable_path.

### Patching `NSBundle.mainBundle`
- This property is overwritten with the guest app's bundle.

### Bypassing Library Validation
- JIT is optional to bypass codesigning. In JIT-less mode, all executables are signed so this does not apply.
- Derived from [Restoring Dyld Memory Loading](https://blog.xpnsec.com/restoring-dyld-memory-loading)

### dlopening the executable
- Call `dlopen` with the guest app's executable
- TweakLoader loads all tweaks in the selected folder
- Find the entry point
- Jump to the entry point
- The guest app's entry point calls `UIApplicationMain` and start up like any other iOS apps.

### Multi-Account support & Keychain Semi-Separation
[128 keychain access groups](./entitlements.xml) are created and LiveContainer allocates them randomly to each container of the same app. So you can create 128 container with different keychain access groups.

## Limitations
- Entitlements from the guest app are not applied to the host app. This isn't a big deal since sideloaded apps requires only basic entitlements.
- App Permissions are globally applied.
- Guest app containers are not sandboxed. This means one guest app can access other guest apps' data.
- App extensions aren't supported. they cannot be registered because: LiveContainer is sandboxed, SpringBoard doesn't know what apps are installed in LiveContainer, and they take up App ID.
- Multitasking can be achieved by using multiple LiveContainer and the multitasking feature. However, while we were able to fix physical keyboard input issue on iPadOS (https://github.com/LiveContainer/LiveContainer/issues/524), iPhone Mirroring uses different checks which still broke it (https://github.com/LiveContainer/LiveContainer/issues/793).
- Remote push notification will not work
- Querying custom URL schemes might not work(?)

## TODO
- Use ChOma instead of custom MachO parser

## License
[GNU Affero General Public License v3.0](https://github.com/LiveContainer/LiveContainer/blob/main/LICENSE)

## Credits
- [xpn's blogpost: Restoring Dyld Memory Loading](https://blog.xpnsec.com/restoring-dyld-memory-loading)
- [LinusHenze's CFastFind](https://github.com/pinauten/PatchfinderUtils/blob/master/Sources/CFastFind/CFastFind.c): [MIT license](https://github.com/pinauten/PatchfinderUtils/blob/master/LICENSE)
- [litehook](https://github.com/opa334/litehook): [MIT license](https://github.com/opa334/litehook/blob/main/LICENSE)
- @haxi0 & @m1337v for icon
- @Vishram1123 for the initial shortcut implementation.
- @hugeBlack for SwiftUI contribution
- @Staubgeborener for automatic AltStore/SideStore source updater
- @fkunn1326 for improved app hiding
- @slds1 for dynamic color feature
- @Vishram1123 for iOS 26+ JIT Script Support
- @StephenDev0 for AltStore source support
- @SideStore for P12 pasring code
- @claration for original Security.framework signer implementation