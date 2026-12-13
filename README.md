# Shahan Density

TrollStore-installable iOS app (SwiftUI, dark, Bengali + English) that changes UI
density on iPhone 7 / iOS 15.8.8 through the Display Zoom mechanism — the same
`canvas_width` / `canvas_height` file Apple's Settings > Display & Brightness >
Display Zoom toggle writes:

    /var/mobile/Library/Preferences/com.apple.iokit.IOMobileGraphicsFamily.plist

Panel output stays 750×1334. The canvas is virtualized and scaled to the panel:

| slider | canvas    | effect                       |
|--------|-----------|------------------------------|
| 0.80×  | 938×1668  | smallest UI, most items      |
| 0.85×  | 882×1568  | smaller icons/text/HUD       |
| 1.00×  | 750×1334  | system default               |
| 1.17×  | 640×1140  | Apple's Zoomed territory     |
| 1.30×  | 576×1026  | biggest UI                   |

Buttons: **Apply / প্রয়োগ**, **Respring / রিসপ্রিং**, **Reset to Default / ডিফল্টে ফিরুন**.

## Two write paths, runtime-probed

1. **Direct** — plain file write. Works only when TrollStore granted the
   `entitlements-full.plist` set (`no-sandbox` etc.). This is the path that works
   on iOS 15.8.8.
2. **MDC** — CVE-2022-46689 (MacDirtyCow) in-place overwrite, as requested.
   Apple patched it in **15.7.2 / 16.2**, so on 15.8.8 the app reports
   `patched on iOS 15.8.8` and does not pretend otherwise. On a vulnerable
   build (15.0–15.7.1, 16.0–16.1.2) it runs the race for real. Constraints:
   the file must already exist (toggle Display Zoom once to create it) and the
   new plist must fit the original length (padded with spaces).

The status card shows which path is available before you press anything.

## Build (macOS only)

    chmod +x build.sh
    ./build.sh

Produces:

- `build/ShahanDensity-full.ipa` — no-sandbox entitlements, direct write. Install first.
- `build/ShahanDensity-mdc.ipa` — no private entitlements, safest launch, MDC path only.

Requires Xcode (iphoneos SDK + swiftc) and `ldid` (`brew install ldid`).

## Install & use

1. Install the `.ipa` with TrollStore.
2. Open **Shahan Density** — the Probe card shows iOS version, Direct status, MDC status.
3. Set the slider, press **Apply**. Status shows the canvas written and which path did it.
4. Press **Respring**. If density did not change after respring, reboot the device —
   backboardd reads the canvas at boot.
5. Restart Free Fire (and any app) after respring so it re-reads the screen.

If the probe says `file missing`, toggle Settings > Display & Brightness >
Display Zoom (Standard → Zoomed → Standard) once, then Apply again.

## Layout

    ShahanDensity/
      build.sh
      entitlements-full.plist      TrollStore no-sandbox set
      entitlements-mdc.plist       empty (normal sandbox)
      Exploit/
        vm_unaligned_copy_switch_race.c/.h   Ian Beer MDC race (XNU test, via DynamicCow)
        helpers.m/.h                        xpc_crasher respring fallback
        respring.c                          killall SpringBoard -> xpc fallback
      ShahanDensity/
        ShahanDensityApp.swift      @main
        ContentView.swift           dark UI, slider, buttons, probe, log
        DensityEngine.swift         canvas math, direct + MDC paths, verify, probe
        MDC.swift                   in-place overwrite: pad, chunk, race
        Respring.swift
        ShahanDensity-Bridging-Header.h
        Info.plist
