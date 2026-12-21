import Foundation

enum CuratedCatalog {
    static let allProjects: [RepoProject] = [
        // 1. Mochi Diffusion (Featured in Home, Favorites & Full Detail Page f_008 / f_016)
        RepoProject(
            owner: "MochiDiffusion",
            name: "MochiDiffusion",
            chineseHeadline: "在 Mac 上离线画画，我的 AI 插画工作台",
            chineseEditorial: "同一个海边黄昏，换一组光影和构图，看看哪张更有故事感。Mochi Diffusion 可以在 Mac 本地通过 Core ML 运行适配的 Stable Diffusion 模型。在图库里点开喜欢的作品，还能回看提示词和参数。模型需要单独下载，使用前记得看对应的许可。",
            englishDescription: "Run Stable Diffusion on Mac natively via Apple Core ML & Neural Engine.",
            stars: 8_042,
            starsDelta1d: 68,
            starsDelta3d: 194,
            starsDelta7d: 430,
            forks: 363,
            language: "Swift",
            license: "GPL-3.0",
            defaultBranch: "main",
            hashtags: ["AI", "苹果", "设计", "ane", "apple", "apple-silicon", "coreml", "macos", "neural-engine"],
            channels: [.recommended, .ai, .apple, .design],
            posterPreset: .mochiAnimeSunset,
            coverHeightRatio: 1.24,
            ownerAvatarURL: "https://avatars.githubusercontent.com/u/120025372?v=4",
            openGraphImageURL: "https://opengraph.githubassets.com/1/MochiDiffusion/MochiDiffusion",
            screenshots: [
                ProjectScreenshotSlide(
                    id: "mochi-1",
                    title: "Core ML 本地画廊与提示词回看工作台",
                    caption: "支持 Apple Silicon 神经网络引擎硬件加速，九宫格图库一键回看正向/反向提示词、Seed 与采样步数",
                    imageURL: nil,
                    showcaseKind: "mochi_gallery"
                ),
                ProjectScreenshotSlide(
                    id: "mochi-2",
                    title: "ControlNet 与离线模型包管理",
                    caption: "零云端上传、零订阅费用，完全在 Mac 本地沙盒离线推理出图",
                    imageURL: nil,
                    showcaseKind: "mochi_inspector"
                )
            ],
            seedRootFiles: [
                RepoFileNode(name: ".github", path: ".github", isDirectory: true, children: [
                    RepoFileNode(name: "workflows", path: ".github/workflows", isDirectory: true),
                    RepoFileNode(name: "FUNDING.yml", path: ".github/FUNDING.yml", isDirectory: false, sizeBytes: 86, inlineContent: "github: [joshua-park]\n")
                ]),
                RepoFileNode(name: "Mochi Diffusion", path: "Mochi Diffusion", isDirectory: true, children: [
                    RepoFileNode(name: "App.swift", path: "Mochi Diffusion/App.swift", isDirectory: false, sizeBytes: 1840, inlineContent: "import SwiftUI\n\n@main\nstruct MochiDiffusionApp: App {\n    @StateObject private var controller = ImageController.shared\n    var body: some Scene {\n        WindowGroup {\n            MainAppView()\n                .environmentObject(controller)\n        }\n    }\n}\n"),
                    RepoFileNode(name: "Model", path: "Mochi Diffusion/Model", isDirectory: true),
                    RepoFileNode(name: "Views", path: "Mochi Diffusion/Views", isDirectory: true)
                ]),
                RepoFileNode(name: "Mochi Diffusion.xcodeproj", path: "Mochi Diffusion.xcodeproj", isDirectory: true),
                RepoFileNode(name: ".gitignore", path: ".gitignore", isDirectory: false, sizeBytes: 612, inlineContent: "DerivedData/\nbuild/\n*.xcuserdata\n.DS_Store\n"),
                RepoFileNode(name: "LICENSE", path: "LICENSE", isDirectory: false, sizeBytes: 35149, inlineContent: "GNU GENERAL PUBLIC LICENSE\nVersion 3, 29 June 2007\n\nCopyright (C) 2007 Free Software Foundation, Inc.\n"),
                RepoFileNode(name: "README.md", path: "README.md", isDirectory: false, sizeBytes: 7420, inlineContent: "# Mochi Diffusion\n\nRun Stable Diffusion on Apple Silicon Macs natively with Core ML.\n")
            ],
            seedTotalRootCount: 12,
            seedReadmeMarkdown: """
            # Mochi Diffusion

            **在 Mac 本地原生运行 Stable Diffusion 的轻量 AI 绘画工作台。**

            ## 核心亮点
            - **Apple Neural Engine 加速**：基于 Apple 官方 `ml-stable-diffusion` 框架，内存占用极低（低至 ~2GB 统一内存即可流畅生成）。
            - **100% 离线隐私保护**：所有提示词与生成图像均保存在本地 Mac，无需联网，不依赖 Python 环境。
            - **EXIF 参数完整内嵌**：生成的每张插画自动记录 Prompt、Negative Prompt、Seed、Scheduler 与步数，随时一键复现。

            ```bash
            # 转换或放入 Core ML 模型目录
            ~/Documents/MochiDiffusion/models/
            ```

            ## 系统要求
            - Apple Silicon (M1 / M2 / M3 / M4) Mac
            - macOS Sonoma 14.0 及以上
            """,
            seedCommits: [
                RepoCommitEvent(id: "mc1", shaShort: "a84c21e", message: "feat(gallery): optimize 3x3 Core ML thumbnail grid rendering & metadata inspector", author: "Joshua Park", dateText: "2 天前", tagBadge: "v4.3"),
                RepoCommitEvent(id: "mc2", shaShort: "7f19b04", message: "perf(ane): reduce peak unified memory pressure on SDXL split_einsum models", author: "Joshua Park", dateText: "5 天前", tagBadge: nil),
                RepoCommitEvent(id: "mc3", shaShort: "3d02e91", message: "i18n(zh-Hans): refine Simplified Chinese prompt sidebar translations", author: "Contributors", dateText: "1 周前", tagBadge: nil)
            ],
            seedComments: [
                DiscussionComment(id: "md-c1", author: "MacCreator", avatarSymbol: "paintbrush.pointed.fill", content: "M2 Air 16G 实测跑 split_einsum 模型非常稳，完全不用装 Conda 和 PyTorch！", dateText: "昨天", likes: 28),
                DiscussionComment(id: "md-c2", author: "SwiftArtisan", avatarSymbol: "sparkles", content: "原生 SwiftUI 做的侧边栏参数检索手感太舒服了，点任意一张历史图就能回填 Seed。", dateText: "3 天前", likes: 15)
            ],
            updatedAtISO: "2026-12-18T10:20:00Z",
            isLiveFetched: false
        ),

        // 2. LocalSend (Featured in Home, Favorites & Source Tree Page f_008 / f_011)
        RepoProject(
            owner: "localsend",
            name: "localsend",
            chineseHeadline: "手机电脑互传文件，终于不用微信了",
            chineseEditorial: "同一个局域网下，iPhone、Mac、Windows、Android 和 Linux 之间互传照片、视频或安装包，再也不用打开微信文件传输助手忍受体积限制与画质压缩。LocalSend 采用端到端 TLS 加密直连，不经过任何外部服务器，断网连路由器也能满速秒传。",
            englishDescription: "An open-source cross-platform alternative to AirDrop over local Wi-Fi.",
            stars: 104_620,
            starsDelta1d: 215,
            starsDelta3d: 640,
            starsDelta7d: 1_480,
            forks: 5_620,
            language: "Dart",
            license: "Apache-2.0",
            defaultBranch: "main",
            hashtags: ["效率", "苹果", "跨平台", "局域网互传", "airdrop", "flutter", "rust", "开源工具"],
            channels: [.recommended, .productivity, .apple, .dev],
            posterPreset: .localSendMintRadar,
            coverHeightRatio: 0.96,
            ownerAvatarURL: "https://avatars.githubusercontent.com/u/115345005?v=4",
            openGraphImageURL: "https://opengraph.githubassets.com/1/localsend/localsend",
            screenshots: [
                ProjectScreenshotSlide(
                    id: "ls-1",
                    title: "跨生态 AirDrop 级局域网闪传",
                    caption: "iPhone 与 Windows / Mac / Android 自动发现附近设备，原图无损满速直传",
                    imageURL: nil,
                    showcaseKind: "localsend_poster"
                )
            ],
            // Exact 21-item root tree shown in video frame f_011.png!
            seedRootFiles: [
                RepoFileNode(name: ".github", path: ".github", isDirectory: true, children: [
                    RepoFileNode(name: "workflows", path: ".github/workflows", isDirectory: true),
                    RepoFileNode(name: "ISSUE_TEMPLATE", path: ".github/ISSUE_TEMPLATE", isDirectory: true),
                    RepoFileNode(name: "dependabot.yml", path: ".github/dependabot.yml", isDirectory: false, sizeBytes: 428, inlineContent: "version: 2\nupdates:\n  - package-ecosystem: \"cargo\"\n    directory: \"/core\"\n    schedule:\n      interval: \"weekly\"\n")
                ]),
                RepoFileNode(name: "app", path: "app", isDirectory: true, children: [
                    RepoFileNode(name: "lib", path: "app/lib", isDirectory: true),
                    RepoFileNode(name: "ios", path: "app/ios", isDirectory: true),
                    RepoFileNode(name: "macos", path: "app/macos", isDirectory: true),
                    RepoFileNode(name: "pubspec.yaml", path: "app/pubspec.yaml", isDirectory: false, sizeBytes: 3420, inlineContent: "name: localsend_app\ndescription: An open source cross-platform alternative to AirDrop\npublish_to: 'none'\nversion: 1.17.0+58\n")
                ]),
                RepoFileNode(name: "cli", path: "cli", isDirectory: true, children: [
                    RepoFileNode(name: "src", path: "cli/src", isDirectory: true),
                    RepoFileNode(name: "Cargo.toml", path: "cli/Cargo.toml", isDirectory: false, sizeBytes: 615, inlineContent: "[package]\nname = \"localsend-cli\"\nversion = \"0.2.0\"\nedition = \"2021\"\n")
                ]),
                RepoFileNode(name: "fastlane", path: "fastlane", isDirectory: true),
                RepoFileNode(name: "packages", path: "packages", isDirectory: true),
                RepoFileNode(name: "server", path: "server", isDirectory: true),
                RepoFileNode(name: "support", path: "support", isDirectory: true),
                RepoFileNode(name: ".fvmrc", path: ".fvmrc", isDirectory: false, sizeBytes: 25, inlineContent: "{\n  \"flutter\": \"3.27.1\"\n}\n"),
                RepoFileNode(name: ".gitignore", path: ".gitignore", isDirectory: false, sizeBytes: 354, inlineContent: ".DS_Store\n.dart_tool/\nbuild/\ntarget/\n*.iml\n.idea/\n.fvm/\n"),
                RepoFileNode(name: ".gitmodules", path: ".gitmodules", isDirectory: false, sizeBytes: 122, inlineContent: "[submodule \"app/assets/web\"]\n\tpath = app/assets/web\n\turl = https://github.com/localsend/web.git\n"),
                RepoFileNode(name: "AGENTS.md", path: "AGENTS.md", isDirectory: false, sizeBytes: 13_120, inlineContent: "# LocalSend Engineering Guidelines\n\n- `app/`: Flutter cross-platform UI client (iOS, macOS, Windows, Android, Linux)\n- `cli/` & `server/`: Rust protocol & signaling helpers\n- Local REST + Multicast UDP discovery over port 53317 with on-the-fly TLS certificates.\n"),
                RepoFileNode(name: "Cargo.lock", path: "Cargo.lock", isDirectory: false, sizeBytes: 130_048, inlineContent: "# This file is automatically @generated by Cargo.\n# It is not intended for manual editing.\nversion = 3\n\n[[package]]\nname = \"localsend\"\nversion = \"1.17.0\"\n"),
                RepoFileNode(name: "Cargo.toml", path: "Cargo.toml", isDirectory: false, sizeBytes: 412, inlineContent: "[workspace]\nmembers = [\"cli\", \"server\"]\nresolver = \"2\"\n"),
                RepoFileNode(name: " README.md".trimmingCharacters(in: .whitespaces), path: "README.md", isDirectory: false, sizeBytes: 18_420, inlineContent: "# LocalSend\n\nShare files to nearby devices. Free, open-source, cross-platform.\n"),
                RepoFileNode(name: "LICENSE", path: "LICENSE", isDirectory: false, sizeBytes: 11_357, inlineContent: "Apache License\nVersion 2.0, January 2004\n")
            ],
            seedTotalRootCount: 21,
            seedReadmeMarkdown: """
            # LocalSend

            **免费、开源、无广告的跨平台局域网文件互传神器（AirDrop 全平台替代方案）。**

            ## 为什么大家都爱用 LocalSend？
            - **去中心化零服务器**：直接通过本地 Wi-Fi / 热点点对点传输，断网环境照样跑满千兆内网带宽。
            - **动态自签名 HTTPS / TLS 加密**：每台设备本地生成证书指纹，杜绝公共 Wi-Fi 嗅探。
            - **全平台覆盖**：iOS、macOS、Windows、Linux、Android 甚至浏览器直传模式（无需接收端安装 App）。

            ```text
            默认发现端口：UDP / TCP 53317
            协议标准：LocalSend Protocol v2.1 (REST + Multicast)
            ```
            """,
            seedCommits: [
                RepoCommitEvent(id: "ls-c1", shaShort: "e41b920", message: "feat(ios): keep background transfer alive via UIApplication background task", author: "Tien Do Nam", dateText: "1 天前", tagBadge: "v1.17.0"),
                RepoCommitEvent(id: "ls-c2", shaShort: "9c82d11", message: "perf(core): accelerate high-concurrency folder streaming throughput", author: "Tien Do Nam", dateText: "4 天前", tagBadge: nil),
                RepoCommitEvent(id: "ls-c3", shaShort: "51a0f8c", message: "docs: update AGENTS.md workspace architecture notes", author: "Contributors", dateText: "1 周前", tagBadge: nil)
            ],
            seedComments: [
                DiscussionComment(id: "ls-cm1", author: "WinMac双持党", avatarSymbol: "paperplane.fill", content: "iPhone 拍完 4K ProRes 视频直接往 Windows 台式机剪辑盘里扔，速度飙到 85MB/s！", dateText: "6 小时前", likes: 64)
            ],
            updatedAtISO: "2026-12-20T09:15:00Z",
            isLiveFetched: false
        ),

        // 3. CodeEdit (Featured in Home & Favorites f_008)
        RepoProject(
            owner: "CodeEditApp",
            name: "CodeEdit",
            chineseHeadline: "用 Swift 写的原生编辑器，颜值和手感都在线",
            chineseEditorial: "厌倦了 Electron 编辑器动辄几个 GB 的内存占用？CodeEdit 完全采用 Swift 与 AppKit/SwiftUI 为 macOS 原生打造，借鉴了 Xcode 的丝滑毛玻璃侧栏与轻快响应手感，毫秒级冷启动，适合日常改脚本、看仓库和轻量开发。",
            englishDescription: "CodeEdit App for macOS – Elevate your code editing experience. Open source, free forever.",
            stars: 23_210,
            starsDelta1d: 45,
            starsDelta3d: 132,
            starsDelta7d: 310,
            forks: 1_140,
            language: "Swift",
            license: "MIT",
            defaultBranch: "main",
            hashtags: ["苹果", "开发", "设计", "swift", "macos", "代码编辑器", "原生应用"],
            channels: [.recommended, .apple, .dev, .design],
            posterPreset: .codeEditPurpleIDE,
            coverHeightRatio: 1.06,
            ownerAvatarURL: "https://avatars.githubusercontent.com/u/101674224?v=4",
            openGraphImageURL: "https://opengraph.githubassets.com/1/CodeEditApp/CodeEdit",
            screenshots: [
                ProjectScreenshotSlide(
                    id: "ce-1",
                    title: "纯正 macOS 原生毛玻璃代码工作区",
                    caption: "Tree-sitter 高速语法高亮 + 内置终端 + Git 变更行内预览，冷启动不到 0.2 秒",
                    imageURL: nil,
                    showcaseKind: "codeedit_poster"
                )
            ],
            seedRootFiles: [
                RepoFileNode(name: ".github", path: ".github", isDirectory: true),
                RepoFileNode(name: "CodeEdit", path: "CodeEdit", isDirectory: true, children: [
                    RepoFileNode(name: "Features", path: "CodeEdit/Features", isDirectory: true),
                    RepoFileNode(name: "CodeEditApp.swift", path: "CodeEdit/CodeEditApp.swift", isDirectory: false, sizeBytes: 2450, inlineContent: "import SwiftUI\n\n@main\nstruct CodeEditApp: App {\n    var body: some Scene {\n        WindowGroup {\n            WelcomeWindowView()\n        }\n    }\n}\n")
                ]),
                RepoFileNode(name: "CodeEditTests", path: "CodeEditTests", isDirectory: true),
                RepoFileNode(name: "Package.resolved", path: "Package.resolved", isDirectory: false, sizeBytes: 18_240, inlineContent: "{\n  \"originHash\": \"codeedit-swiftpm-packages\",\n  \"version\": 3\n}\n"),
                RepoFileNode(name: "README.md", path: "README.md", isDirectory: false, sizeBytes: 9_840, inlineContent: "# CodeEdit for macOS\n\nNative macOS code editor built with Swift.\n")
            ],
            seedTotalRootCount: 11,
            seedReadmeMarkdown: """
            # CodeEdit

            **专为 macOS 打造的纯原生开源代码编辑器。**

            ## 核心特性
            - **零 Electron 负担**：纯 Swift + AppKit / SwiftUI 编写，滚动帧率稳定满 120Hz ProMotion。
            - **Tree-sitter 增量语法引擎**：大文件秒开，支持主流 40+ 编程语言高亮与符号跳转。
            - **内置 Git 与集成终端**：侧边栏直接对比分支差异、切换工作目录。
            """,
            seedCommits: [
                RepoCommitEvent(id: "ce-c1", shaShort: "b12f48a", message: "feat(editor): improve Tree-sitter Swift 6 highlight queries", author: "Austin Condiff", dateText: "2 天前", tagBadge: "v0.3.2"),
                RepoCommitEvent(id: "ce-c2", shaShort: "6a30c19", message: "fix(navigator): preserve expanded folder state across workspace reload", author: "Khan Winter", dateText: "6 天前", tagBadge: nil)
            ],
            seedComments: [
                DiscussionComment(id: "ce-cm1", author: "CocoaDev", avatarSymbol: "chevron.left.forwardslash.chevron.right", content: "平时临时打开 JSON 和 Python 脚本比启动完整 Xcode 快太多了，毛玻璃质感满分。", dateText: "2 天前", likes: 33)
            ],
            updatedAtISO: "2026-12-19T14:10:00Z",
            isLiveFetched: false
        ),

        // 4. Excalidraw (Featured in Favorites f_008)
        RepoProject(
            owner: "excalidraw",
            name: "excalidraw",
            chineseHeadline: "随手画出好看的手绘风流程图",
            chineseEditorial: "写方案或整理架构思路时，规整死板的工业框图往往让人提不起劲。Excalidraw 把每一个矩形、箭头和连接线都渲染成温暖自然的手绘白板质感，支持端到端加密多人实时协作、无限画布和一键导出透明背景 SVG / PNG。",
            englishDescription: "Virtual whiteboard for sketching hand-drawn like diagrams.",
            stars: 137_640,
            starsDelta1d: 188,
            starsDelta3d: 520,
            starsDelta7d: 1_190,
            forks: 9_840,
            language: "TypeScript",
            license: "MIT",
            defaultBranch: "master",
            hashtags: ["设计", "效率", "白板", "流程图", "架构图", "typescript", "自托管"],
            channels: [.recommended, .design, .productivity, .selfHosted],
            posterPreset: .excalidrawSketchFlow,
            coverHeightRatio: 0.94,
            ownerAvatarURL: "https://avatars.githubusercontent.com/u/59452120?v=4",
            openGraphImageURL: "https://opengraph.githubassets.com/1/excalidraw/excalidraw",
            screenshots: [
                ProjectScreenshotSlide(
                    id: "ex-1",
                    title: "手绘质感无限架构白板",
                    caption: "拖拽连线自动吸附，支持 Mermaid 文本一键转手绘架构图",
                    imageURL: nil,
                    showcaseKind: "excalidraw_poster"
                )
            ],
            seedRootFiles: [
                RepoFileNode(name: ".github", path: ".github", isDirectory: true),
                RepoFileNode(name: "excalidraw-app", path: "excalidraw-app", isDirectory: true),
                RepoFileNode(name: "packages", path: "packages", isDirectory: true),
                RepoFileNode(name: "scripts", path: "scripts", isDirectory: true),
                RepoFileNode(name: "package.json", path: "package.json", isDirectory: false, sizeBytes: 4_180, inlineContent: "{\n  \"name\": \"excalidraw-monorepo\",\n  \"private\": true,\n  \"workspaces\": [\"packages/*\", \"excalidraw-app\"]\n}\n"),
                RepoFileNode(name: "README.md", path: "README.md", isDirectory: false, sizeBytes: 8_920, inlineContent: "# Excalidraw\n\nAn open source virtual hand-drawn style whiteboard.\n")
            ],
            seedTotalRootCount: 16,
            seedReadmeMarkdown: """
            # Excalidraw

            **开源手绘风虚拟无限白板，技术博客与系统架构配图首选。**

            ## 亮点功能
            - **手绘算法渲染**：基于 `Rough.js` 生成自然手写线条，汇报与技术文档极具亲和力。
            - **Mermaid 转图表**：直接粘贴 Mermaid 语法即可生成可二次编辑的手绘节点。
            - **Docker 一键自托管**：支持团队内网私有化部署与本地 `.excalidraw` 文件离线存储。
            """,
            seedCommits: [
                RepoCommitEvent(id: "ex-c1", shaShort: "d92e104", message: "feat(mermaid): support sequence & state diagram auto-layout", author: "dwelle", dateText: "1 天前", tagBadge: "v0.18.0")
            ],
            seedComments: [],
            updatedAtISO: "2026-12-20T06:40:00Z",
            isLiveFetched: false
        ),

        // 5. build-your-own-x (Featured in Trending All-Time #1 f_013)
        RepoProject(
            owner: "codecrafters-io",
            name: "build-your-own-x",
            chineseHeadline: "从零做一个自己的数据库或小型搜索引擎",
            chineseEditorial: "真正彻底搞懂一项底层技术的最好方式，就是亲手把它从第一行代码造出来（What I cannot create, I do not understand）。这份超过 56 万 Star 的传奇清单按主题整理了如何从零手写 Git、Docker、数据库、编译器、3D 渲染器、神经网络和操作系统。",
            englishDescription: "Master programming by recreating your favorite technologies from scratch.",
            stars: 569_820,
            starsDelta1d: 490,
            starsDelta3d: 1_410,
            starsDelta7d: 3_280,
            forks: 44_200,
            language: "Markdown",
            license: "CC0-1.0",
            defaultBranch: "master",
            hashtags: ["开发", "底层原理", "造轮子", "数据库", "编译器", "学习路线"],
            channels: [.recommended, .dev],
            posterPreset: .buildYourOwnXPeach,
            coverHeightRatio: 0.96,
            ownerAvatarURL: "https://avatars.githubusercontent.com/u/58904235?v=4",
            openGraphImageURL: "https://opengraph.githubassets.com/1/codecrafters-io/build-your-own-x",
            screenshots: [],
            seedRootFiles: [
                RepoFileNode(name: ".github", path: ".github", isDirectory: true),
                RepoFileNode(name: "README.md", path: "README.md", isDirectory: false, sizeBytes: 68_420, inlineContent: "# Build your own X\n\n> What I cannot create, I do not understand — Richard Feynman.\n\n- Build your own `3D Renderer`\n- Build your own `Database`\n- Build your own `Docker`\n- Build your own `Git`\n- Build your own `Neural Network`\n"),
                RepoFileNode(name: "LICENSE", path: "LICENSE", isDirectory: false, sizeBytes: 1_048, inlineContent: "CC0 1.0 Universal Public Domain Dedication\n")
            ],
            seedTotalRootCount: 4,
            seedReadmeMarkdown: """
            # Build Your Own X

            > “凡我不能创造的，我就还没有真正理解。” —— 理查德·费曼

            ## 热门造轮子实战专题
            - **Build your own Database**：用 C / Rust / Go 从零实现 B+ 树页存储与 SQL 解析器
            - **Build your own Git**：不到 500 行代码实现对象哈希存储、树快照与分支合并
            - **Build your own Docker**：基于 Linux Namespaces 与 Cgroups 手写容器隔离运行时
            - **Build your own Search Engine**：倒排索引、TF-IDF / BM25 排序与分词检索实战
            """,
            seedCommits: [
                RepoCommitEvent(id: "byo-c1", shaShort: "44f1c02", message: "docs: add Rust & Swift build-your-own-kv-store guides", author: "rohitpaulk", dateText: "3 天前", tagBadge: nil)
            ],
            seedComments: [],
            updatedAtISO: "2026-12-17T18:00:00Z",
            isLiveFetched: false
        ),

        // 6. sindresorhus/awesome (Featured in Trending All-Time #2 f_013)
        RepoProject(
            owner: "sindresorhus",
            name: "awesome",
            chineseHeadline: "把 GitHub 当成一座分类图书馆",
            chineseEditorial: "GitHub 上每天诞生无数宝藏仓库，而 awesome 就是整个开源世界的总目录索引卡。从编程语言、人工智能、macOS 精品独立软件到硬件嵌入式、网络安全和音视频创作，每个细分领域都经过社区人工审核精选，顺藤摸瓜能逛一整天。",
            englishDescription: "Awesome lists about all kinds of interesting topics.",
            stars: 554_410,
            starsDelta1d: 410,
            starsDelta3d: 1_180,
            starsDelta7d: 2_760,
            forks: 31_900,
            language: "Markdown",
            license: "CC0-1.0",
            defaultBranch: "main",
            hashtags: ["效率", "开发", "精选索引", "awesome", "开源百科"],
            channels: [.recommended, .productivity, .dev],
            posterPreset: .awesomeDogLavender,
            coverHeightRatio: 1.00,
            ownerAvatarURL: "https://avatars.githubusercontent.com/u/170270?v=4",
            openGraphImageURL: "https://opengraph.githubassets.com/1/sindresorhus/awesome",
            screenshots: [],
            seedRootFiles: [
                RepoFileNode(name: ".github", path: ".github", isDirectory: true),
                RepoFileNode(name: "media", path: "media", isDirectory: true),
                RepoFileNode(name: "readme.md", path: "readme.md", isDirectory: false, sizeBytes: 49_210, inlineContent: "# Awesome\n\nCurated lists of awesome projects across platforms, languages, and domains.\n"),
                RepoFileNode(name: "contributing.md", path: "contributing.md", isDirectory: false, sizeBytes: 5_120, inlineContent: "# Contributing Guidelines\n")
            ],
            seedTotalRootCount: 8,
            seedReadmeMarkdown: """
            # Awesome ✨

            **GitHub 全领域高质量精选清单总入口。**

            ## 分类导航节选
            - **Platforms**：macOS、iOS、Linux、Raspberry Pi、Docker
            - **Programming Languages**：Swift、Rust、Python、TypeScript、Go、Zig
            - **Front-End & Design**：Design Systems、Creative Coding、WebGL、Shaders
            - **AI & Machine Learning**：Local LLMs、Core ML、Whisper、Agent Tools
            """,
            seedCommits: [
                RepoCommitEvent(id: "aw-c1", shaShort: "810e3aa", message: "Add Awesome Local-First Software list", author: "Sindre Sorhus", dateText: "2 天前", tagBadge: nil)
            ],
            seedComments: [],
            updatedAtISO: "2026-12-19T08:30:00Z",
            isLiveFetched: false
        ),

        // 7. morluto/rea (Featured in Trending All-Time #3 f_013)
        RepoProject(
            owner: "morluto",
            name: "rea",
            chineseHeadline: "Reverse engineer anything, Reimagine everything",
            chineseEditorial: "面向现代二进制分析、协议拆解与安全研究的轻量可视化逆向工程学习与工具合集。把晦涩的反汇编控制流图、ELF/Mach-O 结构解析与固件提取梳理得直观清晰，适合安全研究员与底层系统爱好者查阅。",
            englishDescription: "Reverse engineer anything, Reimagine everything.",
            stars: 503_100,
            starsDelta1d: 320,
            starsDelta3d: 910,
            starsDelta7d: 2_040,
            forks: 19_400,
            language: "Rust",
            license: "MIT",
            defaultBranch: "main",
            hashtags: ["开发", "硬件", "逆向工程", "mach-o", "安全研究", "rust"],
            channels: [.dev, .hardware],
            posterPreset: .reaMintLilac,
            coverHeightRatio: 0.96,
            ownerAvatarURL: nil,
            openGraphImageURL: nil,
            screenshots: [],
            seedRootFiles: [
                RepoFileNode(name: "crates", path: "crates", isDirectory: true),
                RepoFileNode(name: "docs", path: "docs", isDirectory: true),
                RepoFileNode(name: "Cargo.toml", path: "Cargo.toml", isDirectory: false, sizeBytes: 1_240, inlineContent: "[workspace]\nmembers = [\"crates/*\"]\n"),
                RepoFileNode(name: "README.md", path: "README.md", isDirectory: false, sizeBytes: 12_400, inlineContent: "# rea\n\nReverse engineer anything, Reimagine everything.\n")
            ],
            seedTotalRootCount: 6,
            seedReadmeMarkdown: """
            # rea

            **Reverse engineer anything, Reimagine everything.**

            - Mach-O / ELF / PE 跨平台二进制头结构快速透视
            - 固件文件系统解包与控制流可视化学习笔记
            """,
            seedCommits: [
                RepoCommitEvent(id: "rea-c1", shaShort: "2f91c4e", message: "feat(macho): parse arm64e chained fixups & Swift metadata sections", author: "morluto", dateText: "4 天前", tagBadge: nil)
            ],
            seedComments: [],
            updatedAtISO: "2026-12-16T11:00:00Z",
            isLiveFetched: false
        ),

        // 8. public-apis/public-apis (Featured in Trending All-Time #4 f_013)
        RepoProject(
            owner: "public-apis",
            name: "public-apis",
            chineseHeadline: "做小应用之前，先找一找能用的 API",
            chineseEditorial: "周末想写个天气小组件、汇率换算器、猫咪图鉴或者诗词金融小工具，却苦于没有后端数据源？public-apis 汇总了上千个免费开放的 REST / GraphQL 接口，并贴心标注了是否需要 API Key、是否支持 HTTPS 以及跨域 CORS 策略。",
            englishDescription: "A collective list of free APIs for use in software and web development.",
            stars: 505_340,
            starsDelta1d: 360,
            starsDelta3d: 1_050,
            starsDelta7d: 2_410,
            forks: 42_100,
            language: "Python",
            license: "MIT",
            defaultBranch: "master",
            hashtags: ["开发", "效率", "免费API", "独立开发", "后端数据"],
            channels: [.recommended, .dev, .productivity],
            posterPreset: .publicApisSkyLavender,
            coverHeightRatio: 0.98,
            ownerAvatarURL: "https://avatars.githubusercontent.com/u/51121562?v=4",
            openGraphImageURL: "https://opengraph.githubassets.com/1/public-apis/public-apis",
            screenshots: [],
            seedRootFiles: [
                RepoFileNode(name: "scripts", path: "scripts", isDirectory: true),
                RepoFileNode(name: "README.md", path: "README.md", isDirectory: false, sizeBytes: 185_200, inlineContent: "# Public APIs\n\nA collective list of free APIs for use in software and web development.\n"),
                RepoFileNode(name: "CONTRIBUTING.md", path: "CONTRIBUTING.md", isDirectory: false, sizeBytes: 4_300, inlineContent: "# Contributing APIs\n")
            ],
            seedTotalRootCount: 5,
            seedReadmeMarkdown: """
            # Public APIs

            **独立开发者必备的免费开放 API 宝库。**

            表格清晰列出每一项接口的：
            - `Auth`（免鉴权 / `apiKey` / `OAuth`）
            - `HTTPS` 支持状态
            - `CORS` 浏览器直连兼容性
            """,
            seedCommits: [
                RepoCommitEvent(id: "pa-c1", shaShort: "19bc82f", message: "chore(validate): verify HTTPS liveness across open weather & finance endpoints", author: "matheusfelipeog", dateText: "5 天前", tagBadge: nil)
            ],
            seedComments: [],
            updatedAtISO: "2026-12-15T15:45:00Z",
            isLiveFetched: false
        ),

        // 9. free-programming-books (Featured in Trending All-Time #5 f_013)
        RepoProject(
            owner: "EbookFoundation",
            name: "free-programming-books",
            chineseHeadline: "按语言找免费编程书，这份书单够看很久",
            chineseEditorial: "由全球志愿者共同维护的合法免费计算机电子书、公开课讲义与交互式编程教程馆藏。不仅有英文原版经典，还专门整理了丰富的简体中文分册，从 Swift、Rust、算法导论到系统架构设计一应俱全。",
            englishDescription: "Freely available programming books in 40+ languages.",
            stars: 404_020,
            starsDelta1d: 240,
            starsDelta3d: 710,
            starsDelta7d: 1_620,
            forks: 62_800,
            language: "Markdown",
            license: "CC-BY-4.0",
            defaultBranch: "main",
            hashtags: ["开发", "电子书", "中文书单", "公开课", "自学编程"],
            channels: [.dev, .productivity],
            posterPreset: .freeBooksPeach,
            coverHeightRatio: 0.96,
            ownerAvatarURL: "https://avatars.githubusercontent.com/u/14127308?v=4",
            openGraphImageURL: "https://opengraph.githubassets.com/1/EbookFoundation/free-programming-books",
            screenshots: [],
            seedRootFiles: [
                RepoFileNode(name: "books", path: "books", isDirectory: true, children: [
                    RepoFileNode(name: "free-programming-books-zh.md", path: "books/free-programming-books-zh.md", isDirectory: false, sizeBytes: 94_120, inlineContent: "# 免费中文编程书籍索引\n\n- Swift / iOS 开发\n- Rust 语言圣经\n- 操作系统导论\n")
                ]),
                RepoFileNode(name: "courses", path: "courses", isDirectory: true),
                RepoFileNode(name: "README.md", path: "README.md", isDirectory: false, sizeBytes: 11_200, inlineContent: "# Free Programming Books\n")
            ],
            seedTotalRootCount: 9,
            seedReadmeMarkdown: """
            # Free Programming Books

            **收录 40+ 种语种的免费正版编程书籍、交互式实验室与大学公开课笔记。**

            - 中文专册：`books/free-programming-books-zh.md`
            """,
            seedCommits: [
                RepoCommitEvent(id: "fpb-c1", shaShort: "67d10aa", message: "docs(zh): add Swift Concurrency & Modern SwiftUI open guides", author: "eshellman", dateText: "3 天前", tagBadge: nil)
            ],
            seedComments: [],
            updatedAtISO: "2026-12-18T04:10:00Z",
            isLiveFetched: false
        ),

        // 10. freeCodeCamp (Featured in Trending All-Time #6 f_013)
        RepoProject(
            owner: "freeCodeCamp",
            name: "freeCodeCamp",
            chineseHeadline: "从第一个网页开始，边写代码边学编程",
            chineseEditorial: "不需要在本地折腾复杂的环境配置，打开网页就能一边看闯关任务、一边在右侧代码沙盒里实时运行通过单元测试。涵盖响应式网页、JavaScript 算法、前端框架、Python 数据分析与机器学习完整免费课程体系。",
            englishDescription: "freeCodeCamp.org's open-source codebase and curriculum.",
            stars: 460_410,
            starsDelta1d: 295,
            starsDelta3d: 880,
            starsDelta7d: 1_950,
            forks: 41_300,
            language: "TypeScript",
            license: "BSD-3-Clause",
            defaultBranch: "main",
            hashtags: ["开发", "全栈学习", "交互式实战", "前端", "python"],
            channels: [.dev],
            posterPreset: .freeCodeCampRose,
            coverHeightRatio: 0.98,
            ownerAvatarURL: "https://avatars.githubusercontent.com/u/9892522?v=4",
            openGraphImageURL: "https://opengraph.githubassets.com/1/freeCodeCamp/freeCodeCamp",
            screenshots: [],
            seedRootFiles: [
                RepoFileNode(name: "client", path: "client", isDirectory: true),
                RepoFileNode(name: "curriculum", path: "curriculum", isDirectory: true),
                RepoFileNode(name: "api", path: "api", isDirectory: true),
                RepoFileNode(name: "package.json", path: "package.json", isDirectory: false, sizeBytes: 6_210, inlineContent: "{\n  \"name\": \"freecodecamp\",\n  \"license\": \"BSD-3-Clause\"\n}\n"),
                RepoFileNode(name: "README.md", path: "README.md", isDirectory: false, sizeBytes: 14_800, inlineContent: "# freeCodeCamp.org\n\nLearn to code for free.\n")
            ],
            seedTotalRootCount: 18,
            seedReadmeMarkdown: """
            # freeCodeCamp.org

            **全球最大的公益交互式编程实战课程仓库。**
            """,
            seedCommits: [
                RepoCommitEvent(id: "fcc-c1", shaShort: "55a19d0", message: "feat(curriculum): interactive TypeScript & full-stack labs", author: "Quincy Larson", dateText: "1 天前", tagBadge: nil)
            ],
            seedComments: [],
            updatedAtISO: "2026-12-20T11:00:00Z",
            isLiveFetched: false
        ),

        // 11. Ollama (AI / Terminal / Trending 1d-7d)
        RepoProject(
            owner: "ollama",
            name: "ollama",
            chineseHeadline: "一行命令在本地跑大模型，断网也能随时对话",
            chineseEditorial: "把复杂的模型量化权重、推理后端和本地 OpenAI 兼容 API 打包成极简的一条命令。无论是在 Mac mini 上跑 DeepSeek、Qwen、Llama 还是接入本地代码助手，下载即用，零配置烦恼。",
            englishDescription: "Get up and running with large language models locally.",
            stars: 142_800,
            starsDelta1d: 620,
            starsDelta3d: 1_840,
            starsDelta7d: 4_120,
            forks: 11_200,
            language: "Go",
            license: "MIT",
            defaultBranch: "main",
            hashtags: ["AI", "本地大模型", "苹果", "llm", "golang", "终端"],
            channels: [.recommended, .ai, .apple, .terminal, .dev],
            posterPreset: .dynamicPastel,
            coverHeightRatio: 1.08,
            ownerAvatarURL: "https://avatars.githubusercontent.com/u/151674099?v=4",
            openGraphImageURL: "https://opengraph.githubassets.com/1/ollama/ollama",
            screenshots: [],
            seedRootFiles: [
                RepoFileNode(name: "cmd", path: "cmd", isDirectory: true),
                RepoFileNode(name: "llama", path: "llama", isDirectory: true),
                RepoFileNode(name: "server", path: "server", isDirectory: true),
                RepoFileNode(name: "main.go", path: "main.go", isDirectory: false, sizeBytes: 420, inlineContent: "package main\n\nimport (\n\t\"context\"\n\t\"github.com/ollama/ollama/cmd\"\n\t\"github.com/spf13/cobra\"\n)\n\nfunc main() {\n\tcobra.CheckErr(cmd.NewCLI().ExecuteContext(context.Background()))\n}\n"),
                RepoFileNode(name: "README.md", path: "README.md", isDirectory: false, sizeBytes: 15_600, inlineContent: "# Ollama\n\nRun LLMs locally with a single command.\n")
            ],
            seedTotalRootCount: 19,
            seedReadmeMarkdown: """
            # Ollama

            ```bash
            ollama run qwen2.5-coder:14b
            ```
            - 原生利用 Apple Silicon Metal GPU 统一显存推理
            - 默认提供 `http://localhost:11434/v1` 本地标准接口
            """,
            seedCommits: [
                RepoCommitEvent(id: "ol-c1", shaShort: "90c12fe", message: "perf(metal): boost KV-cache flash attention throughput on M-series", author: "jmorganca", dateText: "8 小时前", tagBadge: "v0.6.2")
            ],
            seedComments: [],
            updatedAtISO: "2026-12-20T22:10:00Z",
            isLiveFetched: false
        ),

        // 12. IINA (Media / Apple)
        RepoProject(
            owner: "iina",
            name: "iina",
            chineseHeadline: "专为 macOS 设计的现代全能视频播放器",
            chineseEditorial: "基于强大的 mpv 解码内核，却拥有媲美苹果自家应用的高斯毛玻璃悬浮控制栏、触控板手势调速、画中画、HDR 原彩映射与在线字幕自动匹配，彻底告别老旧粗糙的传统播放器界面。",
            englishDescription: "The modern media player for macOS.",
            stars: 41_900,
            starsDelta1d: 85,
            starsDelta3d: 260,
            starsDelta7d: 590,
            forks: 2_680,
            language: "Swift",
            license: "GPL-3.0",
            defaultBranch: "develop",
            hashtags: ["影音", "苹果", "设计", "swift", "mpv", "hdr", "播放器"],
            channels: [.recommended, .media, .apple, .design],
            posterPreset: .dynamicPastel,
            coverHeightRatio: 0.95,
            ownerAvatarURL: "https://avatars.githubusercontent.com/u/28653478?v=4",
            openGraphImageURL: "https://opengraph.githubassets.com/1/iina/iina",
            screenshots: [],
            seedRootFiles: [
                RepoFileNode(name: "iina", path: "iina", isDirectory: true),
                RepoFileNode(name: "other", path: "other", isDirectory: true),
                RepoFileNode(name: "iina.xcodeproj", path: "iina.xcodeproj", isDirectory: true),
                RepoFileNode(name: "README.md", path: "README.md", isDirectory: false, sizeBytes: 8_410, inlineContent: "# IINA\n\nThe modern media player for macOS.\n")
            ],
            seedTotalRootCount: 10,
            seedReadmeMarkdown: """
            # IINA

            **macOS 上颜值与解码实力兼具的现代开源播放器。**
            - 原生支持 Force Touch、画中画 (PiP) 与 Apple Silicon 硬件解码
            - 支持流媒体直链播放与自定义插件系统
            """,
            seedCommits: [
                RepoCommitEvent(id: "ii-c1", shaShort: "3a71f09", message: "feat(hdr): refine Extended Dynamic Range tone-mapping on XDR displays", author: "ColliderLI", dateText: "3 天前", tagBadge: "v1.4.0")
            ],
            seedComments: [],
            updatedAtISO: "2026-12-18T19:00:00Z",
            isLiveFetched: false
        ),

        // 13. whisper.cpp (AI / Media)
        RepoProject(
            owner: "ggerganov",
            name: "whisper.cpp",
            chineseHeadline: "零依赖离线语音转文字，手机和电脑都能跑",
            chineseEditorial: "用纯 C/C++ 无第三方臃肿依赖重写的 OpenAI Whisper 语音识别推理引擎，针对 Apple Core ML、ARM NEON 和 Metal 做了极致指令集优化，在 iPhone 和 Mac 本地就能把会议录音或视频秒转成带时间轴的精准中文字幕。",
            englishDescription: "Port of OpenAI's Whisper model in C/C++ with Apple Silicon & iOS support.",
            stars: 44_300,
            starsDelta1d: 145,
            starsDelta3d: 420,
            starsDelta7d: 960,
            forks: 4_810,
            language: "C++",
            license: "MIT",
            defaultBranch: "master",
            hashtags: ["AI", "影音", "苹果", "语音识别", "字幕生成", "ios", "coreml"],
            channels: [.ai, .media, .apple, .dev],
            posterPreset: .dynamicPastel,
            coverHeightRatio: 1.02,
            ownerAvatarURL: "https://avatars.githubusercontent.com/u/1991296?v=4",
            openGraphImageURL: "https://opengraph.githubassets.com/1/ggerganov/whisper.cpp",
            screenshots: [],
            seedRootFiles: [
                RepoFileNode(name: "examples", path: "examples", isDirectory: true, children: [
                    RepoFileNode(name: "whisper.swiftui", path: "examples/whisper.swiftui", isDirectory: true)
                ]),
                RepoFileNode(name: "models", path: "models", isDirectory: true),
                RepoFileNode(name: "src", path: "src", isDirectory: true),
                RepoFileNode(name: "CMakeLists.txt", path: "CMakeLists.txt", isDirectory: false, sizeBytes: 5_480, inlineContent: "cmake_minimum_required(VERSION 3.14)\nproject(\"whisper.cpp\" C CXX)\n"),
                RepoFileNode(name: "README.md", path: "README.md", isDirectory: false, sizeBytes: 24_100, inlineContent: "# whisper.cpp\n\nHigh-performance inference of OpenAI's Whisper automatic speech recognition model.\n")
            ],
            seedTotalRootCount: 15,
            seedReadmeMarkdown: """
            # whisper.cpp

            **轻量极速的本地离线语音识别引擎，内置 `whisper.swiftui` iOS 原生示例工程。**
            """,
            seedCommits: [
                RepoCommitEvent(id: "wh-c1", shaShort: "c41e822", message: "ios: update whisper.swiftui Metal shader buffer pooling", author: "Georgi Gerganov", dateText: "2 天前", tagBadge: "v1.7.4")
            ],
            seedComments: [],
            updatedAtISO: "2026-12-19T16:25:00Z",
            isLiveFetched: false
        ),

        // 14. exelban/stats (Apple / Hardware / Productivity)
        RepoProject(
            owner: "exelban",
            name: "stats",
            chineseHeadline: "藏在 Mac 顶部菜单栏里的硬件状态仪表盘",
            chineseEditorial: "实时在菜单栏优雅显示 CPU 大小核负载、GPU 占用、统一内存压力、SSD 读写速率、实时上下行网速、机身传感器温度与蓝牙耳机电量。全部模块化可开关，纯 Swift 编写轻巧省电。",
            englishDescription: "macOS system monitor in your menu bar.",
            stars: 32_600,
            starsDelta1d: 92,
            starsDelta3d: 275,
            starsDelta7d: 610,
            forks: 1_050,
            language: "Swift",
            license: "MIT",
            defaultBranch: "master",
            hashtags: ["苹果", "硬件", "效率", "菜单栏工具", "系统监控", "swift"],
            channels: [.apple, .hardware, .productivity],
            posterPreset: .dynamicPastel,
            coverHeightRatio: 0.92,
            ownerAvatarURL: "https://avatars.githubusercontent.com/u/13332412?v=4",
            openGraphImageURL: "https://opengraph.githubassets.com/1/exelban/stats",
            screenshots: [],
            seedRootFiles: [
                RepoFileNode(name: "Modules", path: "Modules", isDirectory: true),
                RepoFileNode(name: "Stats", path: "Stats", isDirectory: true),
                RepoFileNode(name: "Kit", path: "Kit", isDirectory: true),
                RepoFileNode(name: "README.md", path: "README.md", isDirectory: false, sizeBytes: 11_300, inlineContent: "# Stats\n\nmacOS system monitor in your menu bar.\n")
            ],
            seedTotalRootCount: 9,
            seedReadmeMarkdown: """
            # Stats

            **免费开源的 macOS 菜单栏全维硬件监控工具（iStat Menus 开源替代首选）。**
            """,
            seedCommits: [
                RepoCommitEvent(id: "st-c1", shaShort: "71b0e12", message: "feat(SMC): support M4 Pro / Max thermal sensor keys", author: "Serhiy Mytrovtsiy", dateText: "1 天前", tagBadge: "v2.11.22")
            ],
            seedComments: [],
            updatedAtISO: "2026-12-20T13:10:00Z",
            isLiveFetched: false
        ),

        // 15. DarkFlippers/unleashed-firmware (Hardware)
        RepoProject(
            owner: "DarkFlippers",
            name: "unleashed-firmware",
            chineseHeadline: "硬件极客口袋多功能工具的社区增强固件",
            chineseEditorial: "为便携式无线电与红外硬件调试设备打造的开源固件分支，集成了更丰富的 Sub-GHz 协议分析器、NFC/RFID 调试脚本、GPIO 传感器扩展面板与 UI 动画包，代码结构极其清晰，是学习嵌入式 C 与 RTOS 的绝佳范本。",
            englishDescription: "Flipper Zero Unleashed Firmware with extended hardware protocols & GPIO apps.",
            stars: 20_400,
            starsDelta1d: 64,
            starsDelta3d: 185,
            starsDelta7d: 420,
            forks: 1_760,
            language: "C",
            license: "GPL-3.0",
            defaultBranch: "dev",
            hashtags: ["硬件", "嵌入式", "固件", "gpio", "nfc", "rtos"],
            channels: [.hardware, .dev],
            posterPreset: .dynamicPastel,
            coverHeightRatio: 1.04,
            ownerAvatarURL: "https://avatars.githubusercontent.com/u/109819152?v=4",
            openGraphImageURL: "https://opengraph.githubassets.com/1/DarkFlippers/unleashed-firmware",
            screenshots: [],
            seedRootFiles: [
                RepoFileNode(name: "applications", path: "applications", isDirectory: true),
                RepoFileNode(name: "furi", path: "furi", isDirectory: true),
                RepoFileNode(name: "targets", path: "targets", isDirectory: true),
                RepoFileNode(name: "fbt", path: "fbt", isDirectory: false, sizeBytes: 1_620, inlineContent: "#!/usr/bin/env bash\n# Flipper Build Tool entrypoint\n"),
                RepoFileNode(name: "README.md", path: "README.md", isDirectory: false, sizeBytes: 9_800, inlineContent: "# Unleashed Firmware\n")
            ],
            seedTotalRootCount: 14,
            seedReadmeMarkdown: """
            # Unleashed Firmware

            **模块化嵌入式 C / FreeRTOS 硬件协议探索固件。**
            """,
            seedCommits: [
                RepoCommitEvent(id: "uf-c1", shaShort: "8c03d44", message: "feat(gpio): add I2C OLED & BME280 environmental scanner module", author: "xMasterX", dateText: "2 天前", tagBadge: "unlshd-081")
            ],
            seedComments: [],
            updatedAtISO: "2026-12-19T20:00:00Z",
            isLiveFetched: false
        ),

        // 16. immich-app/immich (Media / Self-Hosted / AI)
        RepoProject(
            owner: "immich-app",
            name: "immich",
            chineseHeadline: "在自己家 NAS 上搭一套媲美 iCloud 的私有相册",
            chineseEditorial: "手机原图与实况照片（Live Photo）自动后台无损备份到自家服务器，本地跑 CLIP 语义搜索（直接搜“海边的落日”或“橘猫”秒出照片）、人脸聚类与地图足迹，iOS 客户端滑动丝滑跟手。",
            englishDescription: "High performance self-hosted photo and video management solution.",
            stars: 72_400,
            starsDelta1d: 380,
            starsDelta3d: 1_120,
            starsDelta7d: 2_540,
            forks: 3_820,
            language: "TypeScript",
            license: "AGPL-3.0",
            defaultBranch: "main",
            hashtags: ["影音", "自托管", "AI", "私有相册", "nas", "livephoto"],
            channels: [.recommended, .media, .selfHosted, .ai],
            posterPreset: .dynamicPastel,
            coverHeightRatio: 1.06,
            ownerAvatarURL: "https://avatars.githubusercontent.com/u/109746326?v=4",
            openGraphImageURL: "https://opengraph.githubassets.com/1/immich-app/immich",
            screenshots: [],
            seedRootFiles: [
                RepoFileNode(name: "docker", path: "docker", isDirectory: true),
                RepoFileNode(name: "machine-learning", path: "machine-learning", isDirectory: true),
                RepoFileNode(name: "mobile", path: "mobile", isDirectory: true),
                RepoFileNode(name: "server", path: "server", isDirectory: true),
                RepoFileNode(name: "README.md", path: "README.md", isDirectory: false, sizeBytes: 12_900, inlineContent: "# Immich\n\nSelf-hosted photo and video backup solution directly from your mobile phone.\n")
            ],
            seedTotalRootCount: 17,
            seedReadmeMarkdown: """
            # Immich

            **高性能自托管家庭私有云相册，完整支持 iOS Live Photo、RAW 与本地 AI 语义搜图。**
            """,
            seedCommits: [
                RepoCommitEvent(id: "im-c1", shaShort: "f02a891", message: "feat(ios): background PhotoKit delta sync acceleration", author: "alextran1502", dateText: "12 小时前", tagBadge: "v1.126.0")
            ],
            seedComments: [],
            updatedAtISO: "2026-12-20T19:45:00Z",
            isLiveFetched: false
        )
    ]
}
