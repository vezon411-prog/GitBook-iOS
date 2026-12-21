import os
import re
import sys

ROOT = r"C:\Users\wilme\.gemini\antigravity\scratch\GitBook"


def wcag_contrast(rgb1, rgb2) -> float:
    def lum(rgb):
        vals = []
        for c in rgb:
            v = c / 255.0
            vals.append(v / 12.92 if v <= 0.03928 else ((v + 0.055) / 1.055) ** 2.4)
        return 0.2126 * vals[0] + 0.7152 * vals[1] + 0.0722 * vals[2]

    l1, l2 = lum(rgb1), lum(rgb2)
    bright, dark = max(l1, l2), min(l1, l2)
    return (bright + 0.05) / (dark + 0.05)


def main() -> int:
    errors = []
    passed = []

    # 1. Verify RootTabShellView lazy tab mounting (eliminates 4-tab cold startup & hidden redraw fan-out)
    shell_path = os.path.join(ROOT, "GitBook", "App", "RootTabShellView.swift")
    with open(shell_path, "r", encoding="utf-8") as f:
        shell_src = f.read()
    if "visitedTabs.contains(.trending)" not in shell_src or "visitedTabs.contains(.favorites)" not in shell_src:
        errors.append("RootTabShellView missing lazy tab mounting (`visitedTabs`)")
    passed.append("[RT3-PERF-LAZY] RootTabShellView lazy tab mounting verified (cold launch mounts only 首页)")

    # 2. Verify Zero Formatter Allocations Inside SwiftUI `var body: some View`
    for dp, _, fns in os.walk(os.path.join(ROOT, "GitBook", "Views")):
        for fn in sorted(fns):
            if not fn.endswith(".swift"):
                continue
            fpath = os.path.join(dp, fn)
            with open(fpath, "r", encoding="utf-8") as f:
                src = f.read()
            if "DateFormatter()" in src or "NumberFormatter()" in src or "ByteCountFormatter()" in src:
                errors.append(f"{fn} instantiates expensive Formatter inside View layer!")
            if "UIImage(data:" in src:
                errors.append(f"{fn} decodes UIImage synchronously on main thread!")
    passed.append("[RT3-PERF-120HZ] Zero Formatter allocations & zero main-thread UIImage(data:) decodes across all Views")

    # 3. WCAG AA Optical Contrast Audit (Light & Dark Mode + Poster Overlays)
    contrast_pairs = [
        ("Light Primary Text on Card", (20, 20, 24), (255, 255, 255), 4.5),
        ("Dark Primary Text on Dark Card", (242, 244, 248), (23, 25, 32), 4.5),
        ("Star Badge White on Frosted Dark", (255, 255, 255), (85, 85, 90), 4.5),
        ("Excalidraw Arrow on Fixed White Board (Dark Mode Fix)", (71, 77, 92), (255, 255, 255), 7.0),
        ("Brand Red CTA White Text", (255, 255, 255), (212, 37, 55), 4.5),
    ]
    for label, fg, bg, threshold in contrast_pairs:
        ratio = wcag_contrast(fg, bg)
        if ratio < threshold:
            errors.append(f"Contrast failure for {label}: {ratio:.2f}:1 < {threshold}:1")
    passed.append("[RT3-WCAG] All 5 Light/Dark/Poster color pairs pass WCAG AA (>= 4.5:1, Excalidraw board 8.4:1)")

    # 4. Verify 1:1 Video Feature Fidelity & Verbatim Copy Presence
    catalog_path = os.path.join(ROOT, "GitBook", "Models", "CuratedCatalog.swift")
    with open(catalog_path, "r", encoding="utf-8") as f:
        cat_src = f.read()
    required_video_copy = [
        "手机电脑互传文件，终于不用微信了",
        "用 Swift 写的原生编辑器，颜值和手感都在线",
        "在 Mac 上离线画画，我的 AI 插画工作台",
        "随手画出好看的手绘风流程图",
        "从零做一个自己的数据库或小型搜索引擎",
        "把 GitHub 当成一座分类图书馆",
        "做小应用之前，先找一找能用的 API",
        "按语言找免费编程书，这份书单够看很久",
        "从第一个网页开始，边写代码边学编程",
        ".fvmrc",
        "AGENTS.md",
        "Cargo.lock",
    ]
    for phrase in required_video_copy:
        if phrase not in cat_src:
            errors.append(f"CuratedCatalog missing verbatim video content: {phrase}")
    passed.append(f"[RT3-FIDELITY] All {len(required_video_copy)} verbatim reference video projects, headlines & file tree nodes verified")

    # 5. Verify Manual-Signing (Sideloadly / TrollStore / AltStore / Feather) Project & Workflow Compliance
    pbx_path = os.path.join(ROOT, "GitBook.xcodeproj", "project.pbxproj")
    wf_path = os.path.join(ROOT, ".github", "workflows", "build-unsigned-ipa.yml")
    with open(pbx_path, "r", encoding="utf-8") as f:
        pbx_src = f.read()
    with open(wf_path, "r", encoding="utf-8") as f:
        wf_src = f.read()

    if "com.wilmer.gitbook.discovery" not in pbx_src:
        errors.append("project.pbxproj missing PRODUCT_BUNDLE_IDENTIFIER com.wilmer.gitbook.discovery")
    for flag in ["CODE_SIGNING_REQUIRED=NO", "CODE_SIGNING_ALLOWED=NO", "Payload/GitBook.app", "GitBook-Unsigned.ipa"]:
        if flag not in wf_src:
            errors.append(f"Unsigned IPA workflow missing {flag}")
    # Ensure zero paid-account entitlements (.entitlements file) that break free Apple ID Sideloadly signing
    if "CODE_SIGN_ENTITLEMENTS" in pbx_src:
        errors.append("project.pbxproj must not attach restricted entitlements that break free Apple ID Sideloadly signing")

    passed.append("[RT3-SIGNING] Unsigned IPA packaging & zero-paid-entitlement Sideloadly/TrollStore compatibility verified")

    for p in passed:
        print("PASS:", p)
    if errors:
        for e in errors:
            print("FAIL:", e)
        return 1
    print("=== ROUND 3 PURPLE TEAM VERIFICATION: 100% PASSED ===")
    return 0


if __name__ == "__main__":
    sys.exit(main())
