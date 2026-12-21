# GitBook — iPhone 上的开源项目发现工具

> **像刷小红书一样，逛 GitHub。**  
> 先看效果图和中文精选，遇到感兴趣的项目，再点开 README 和源码。不登录也能逛。

## 核心界面与功能（1:1 还原参考视频）
- **首页（`关注 / 发现 / 最新` + `推荐 AI 效率 苹果 设计 影音 硬件 开发 +`）**：小红书式不等高双列瀑布流海报卡片、右上角 `★ Star` 胶囊、两行精选中文标题、作者头像与红心点赞，支持下拉直连 GitHub REST API 实时刷新。
- **热榜（`总榜 / 1 天 / 3 天 / 7 天 / 最新`）**：一键查看累计高星神作与近 1/3/7 天涨星黑马榜。
- **收藏夹（`收藏 / 喜欢 / GitHub Star` 独立分开看）**：本机书签收藏、红心喜欢与 GitHub Star 严格分桶持久化，支持免密输入公开 GitHub 用户名同步 Star 清单。
- **项目详情页（先看效果图再读代码）**：支持全屏双指捏合/双击放大项目截图、阅读精选中文导读、点击蓝色 `#标签` 联动检索、点亮 `GitHub Star`、直达源码或 README，底部配备小红书同款 `参与讨论...` + 点赞/收藏/评论/分享互动栏。
- **仓库直达页（`README / 源码 / 动态`）**：分支面包屑导航、`筛选本层文件` 瞬时过滤、天蓝文件夹与带字节体积的文件列表、带行号语法着色代码阅读器、原生 Markdown 渲染与最近 Commit 动态流。
- **中间红底 `+` 收录台 & 钥匙串安全鉴权**：输入任意 `owner/repo` 或仓库链接即可生成专属中文导读卡片；可选 GitHub Token 加密存储于 iOS 系统 `Keychain`（零明文落盘）。

## 编译未签名安装包（`GitBook-Unsigned.ipa`）用于手动签名

由于 Windows 无法本地运行 Xcode 编译器，仓库已内置免签打包流水线（[build-unsigned-ipa.yml](.github/workflows/build-unsigned-ipa.yml) 与 [codemagic.yaml](codemagic.yaml)）：

```powershell
cd "C:\Users\wilme\.gemini\antigravity\scratch\GitBook"
git remote add origin https://github.com/<你的GitHub用户名>/GitBook-iOS.git
git push -u origin main
```

推送后在 GitHub 仓库 **Actions** 页面等待约 1~2 分钟，即可下载 **`GitBook-Unsigned.ipa`**，随后使用 **Sideloadly / Feather / AltStore / TrollStore** 手动签名安装到真机。
