import SwiftUI

/// Screen 6: `我的` Tab — Guest-First ("不登录也能逛") + Verified Keychain GitHub Token, Live Quota, On-Device Translation & Browsing Footprint
struct ProfileView: View {
    @ObservedObject var catalog: CatalogCoordinator
    @ObservedObject var engagement: UserEngagementStore
    @ObservedObject var translator: TranslationCenter
    let onOpenSearch: (String?) -> Void

    @State private var tokenDraft: String = ""
    @State private var hasSavedToken: Bool = false
    @State private var verifiedLogin: String?
    @State private var isVerifyingToken = false
    @State private var usernameDraft: String = ""
    @State private var syncFeedback: String?
    @State private var syncFeedbackIsError: Bool = false
    @State private var isSyncingStars = false
    @State private var rateSnapshot: GitHubRateSnapshot?
    @State private var selectedProject: RepoProject?

    var body: some View {
        let recentProjects = engagement.recentViewedIDs.compactMap { catalog.project(for: $0) }

        VStack(spacing: 0) {
            HStack {
                Text("我的")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(GBTheme.primaryText)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 44)
            .background(GBTheme.cardSurface)

            Divider().overlay(GBTheme.hairline)

            ScrollView {
                VStack(spacing: 14) {
                    // Brand Identity & Stats Card
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 14) {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(GBTheme.brandRed)
                                .frame(width: 56, height: 56)
                                .overlay {
                                    VStack(spacing: 1) {
                                        Image(systemName: "cat.fill")
                                            .font(.system(size: 18, weight: .bold))
                                            .foregroundStyle(.white)
                                        Text("< >")
                                            .font(.system(size: 12, weight: .black, design: .rounded))
                                            .foregroundStyle(.white)
                                    }
                                }

                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text(engagement.githubUsername.isEmpty ? "GitBook 本地探索者" : "@\(engagement.githubUsername)")
                                        .font(.system(size: 17, weight: .bold))
                                        .foregroundStyle(GBTheme.primaryText)
                                    if verifiedLogin != nil || hasSavedToken {
                                        Image(systemName: "checkmark.seal.fill")
                                            .font(.system(size: 13.5))
                                            .foregroundStyle(Color.green)
                                    }
                                }
                                Text("不登录也能逛 · 实时直连 GitHub 开源世界")
                                    .font(.system(size: 12.5))
                                    .foregroundStyle(GBTheme.secondaryText)
                            }
                            Spacer()
                        }

                        Divider().overlay(GBTheme.hairline)

                        HStack(spacing: 0) {
                            statColumn(count: engagement.bookmarkedIDs.count, label: "本机收藏")
                            statColumn(count: engagement.likedIDs.count, label: "喜欢")
                            statColumn(count: engagement.githubStarredIDs.count, label: "GitHub Star")
                            statColumn(count: engagement.followedOwners.count, label: "关注作者")
                        }
                    }
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(GBTheme.cardSurface))

                    // Optional Public Username Star Sync & Verified Keychain PAT Card
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Text("GitHub 连接与配额")
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundStyle(GBTheme.primaryText)
                            Spacer()
                            if let snap = rateSnapshot {
                                Text(snap.isAuthenticated ? "已鉴权 (5000/h)" : "免登录模式")
                                    .font(.system(size: 11.5, weight: .semibold))
                                    .foregroundStyle(snap.isAuthenticated ? Color.green : GBTheme.secondaryText)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(Capsule().fill(GBTheme.pillTrack))
                            }
                        }

                        if let snap = rateSnapshot, (snap.coreRemaining != nil || snap.searchRemaining != nil) {
                            HStack(spacing: 12) {
                                if let cr = snap.coreRemaining, let cl = snap.coreLimit {
                                    Text("核心接口：\(cr)/\(cl)")
                                }
                                if let sr = snap.searchRemaining, let sl = snap.searchLimit {
                                    Text("搜索配额：\(sr)/\(sl)")
                                }
                            }
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(GBTheme.secondaryText)
                        }

                        HStack(spacing: 8) {
                            TextField(hasSavedToken ? "留空同步当前授权账号，或填用户名" : "输入公开 GitHub 用户名免密同步 Star", text: $usernameDraft)
                                .font(.system(size: 13.5))
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .padding(.horizontal, 11)
                                .frame(height: 38)
                                .background(RoundedRectangle(cornerRadius: 9).fill(GBTheme.pillTrack))

                            Button {
                                Task { await syncUserStars() }
                            } label: {
                                Text(isSyncingStars ? "同步中" : "同步 Star")
                                    .font(.system(size: 13, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 14)
                                    .frame(height: 38)
                                    .background(RoundedRectangle(cornerRadius: 9).fill(GBTheme.brandRed))
                            }
                            .buttonStyle(.plain)
                            .disabled(isSyncingStars || (!hasSavedToken && usernameDraft.trimmingCharacters(in: .whitespaces).isEmpty))
                        }

                        HStack(spacing: 8) {
                            SecureField(hasSavedToken ? "已加密保存在系统钥匙串（Keychain）" : "可选：填入 GitHub Token 解锁 5000 次/时", text: $tokenDraft)
                                .font(.system(size: 13))
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .padding(.horizontal, 11)
                                .frame(height: 38)
                                .background(RoundedRectangle(cornerRadius: 9).fill(GBTheme.pillTrack))

                            if hasSavedToken && tokenDraft.isEmpty {
                                Button("清除") {
                                    KeychainTokenStore.deleteToken()
                                    hasSavedToken = false
                                    verifiedLogin = nil
                                    syncFeedbackIsError = false
                                    syncFeedback = "已从系统钥匙串安全移除 Token"
                                    Task { rateSnapshot = await GitHubAPIService.shared.rateSnapshot() }
                                }
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(GBTheme.brandRed)
                            } else {
                                Button {
                                    Task { await saveAndVerifyToken() }
                                } label: {
                                    if isVerifyingToken {
                                        ProgressView().scaleEffect(0.75)
                                    } else {
                                        Text("验证并保存")
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(GBTheme.brandRed)
                                    }
                                }
                                .buttonStyle(.plain)
                                .disabled(isVerifyingToken || tokenDraft.trimmingCharacters(in: .whitespaces).isEmpty)
                            }
                        }

                        if let feedback = syncFeedback {
                            Text(feedback)
                                .font(.system(size: 12))
                                .foregroundStyle(syncFeedbackIsError ? GBTheme.brandRed : Color.green)
                        }
                    }
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(GBTheme.cardSurface))

                    // Appearance, Translation & Cache Controls
                    VStack(alignment: .leading, spacing: 14) {
                        Text("体验与缓存")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundStyle(GBTheme.primaryText)

                        SegmentedPillBar(
                            items: AppearancePreference.allCases,
                            selection: $engagement.appearance,
                            titleProvider: { $0.rawValue }
                        )

                        Toggle(isOn: $translator.isAutoTranslateEnabled) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("自动翻译英文项目简介")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(GBTheme.primaryText)
                                Text(translator.isSupported
                                     ? "使用 Apple iOS 端侧系统翻译，免费且保护隐私"
                                     : "在 iOS 18+ 真机上自动启用系统端侧翻译")
                                    .font(.system(size: 11.5))
                                    .foregroundStyle(GBTheme.secondaryText)
                            }
                        }
                        .tint(GBTheme.brandRed)

                        if let trMsg = translator.statusMessage {
                            Text(trMsg)
                                .font(.system(size: 11.5))
                                .foregroundStyle(GBTheme.secondaryText)
                        }

                        Divider().overlay(GBTheme.hairline)

                        Button {
                            Task {
                                await RemoteImageLoader.shared.clearAll()
                                await GitHubAPIService.shared.clearMemoryCaches()
                                await ReadmeMediaResolver.shared.clearAll()
                                await catalog.clearFeedCaches()
                                translator.clearAll()
                                GBHaptics.success()
                                syncFeedbackIsError = false
                                syncFeedback = "已清空图片、信息流、README 媒体与翻译缓存"
                            }
                        } label: {
                            HStack {
                                Label("清理全部本地缓存", systemImage: "trash")
                                    .font(.system(size: 14))
                                    .foregroundStyle(GBTheme.primaryText)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12))
                                    .foregroundStyle(GBTheme.tertiaryText)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(GBTheme.cardSurface))

                    // Recent Browsing History
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("最近浏览（\(recentProjects.count)）")
                                .font(.system(size: 14.5, weight: .bold))
                                .foregroundStyle(GBTheme.primaryText)
                            Spacer()
                            if !recentProjects.isEmpty {
                                Button("清空") {
                                    engagement.clearRecentHistory()
                                }
                                .font(.system(size: 12.5))
                                .foregroundStyle(GBTheme.secondaryText)
                            }
                        }

                        if recentProjects.isEmpty {
                            Text("点开过的开源项目会自动记录在这里，方便随时回看源码")
                                .font(.system(size: 13))
                                .foregroundStyle(GBTheme.secondaryText)
                                .padding(.vertical, 6)
                        } else {
                            ForEach(recentProjects.prefix(12)) { proj in
                                Button {
                                    selectedProject = proj
                                } label: {
                                    HStack(spacing: 10) {
                                        OwnerMiniAvatarView(owner: proj.owner, avatarURL: proj.ownerAvatarURL, size: 28)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(proj.fullName)
                                                .font(.system(size: 14, weight: .semibold))
                                                .foregroundStyle(GBTheme.primaryText)
                                            Text(translator.displayHeadline(for: proj))
                                                .font(.system(size: 12))
                                                .foregroundStyle(GBTheme.secondaryText)
                                                .lineLimit(1)
                                        }
                                        Spacer()
                                        Text("★ \(proj.formattedStars)")
                                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                                            .foregroundStyle(GBTheme.secondaryText)
                                    }
                                    .padding(.vertical, 4)
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(GBTheme.cardSurface))

                    Text("GitBook v1.1.0 · 像刷小红书一样逛 GitHub")
                        .font(.system(size: 11.5))
                        .foregroundStyle(GBTheme.tertiaryText)
                        .padding(.top, 4)
                }
                .padding(12)
                .padding(.bottom, 24)
            }
            .background(GBTheme.canvasBackground)
        }
        .background(GBTheme.cardSurface)
        .toolbar(.hidden, for: .navigationBar)
        .gbNavigationDestination(item: $selectedProject) { proj in
            ProjectDetailView(
                projectID: proj.id,
                fallbackProject: proj,
                catalog: catalog,
                engagement: engagement,
                translator: translator,
                onTapHashtag: { tag in
                    onOpenSearch(tag)
                }
            )
        }
        .task {
            usernameDraft = engagement.githubUsername
            hasSavedToken = (KeychainTokenStore.readToken() != nil)
            rateSnapshot = await GitHubAPIService.shared.rateSnapshot()
        }
    }

    private func statColumn(count: Int, label: String) -> some View {
        VStack(spacing: 4) {
            Text("\(count)")
                .font(.system(size: 18, weight: .bold, design: .rounded))
                .foregroundStyle(GBTheme.primaryText)
            Text(label)
                .font(.system(size: 11.5))
                .foregroundStyle(GBTheme.secondaryText)
        }
        .frame(maxWidth: .infinity)
    }

    private func saveAndVerifyToken() async {
        let candidate = tokenDraft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard KeychainTokenStore.isValidTokenFormat(candidate) else {
            syncFeedbackIsError = true
            syncFeedback = "Token 格式不合法（应为 10~256 位可见 ASCII 字符）"
            return
        }
        isVerifyingToken = true
        syncFeedback = nil
        _ = KeychainTokenStore.saveToken(candidate)
        do {
            let profile = try await GitHubAPIService.shared.verifyAuthenticatedUser()
            tokenDraft = ""
            hasSavedToken = true
            verifiedLogin = profile.login
            engagement.updateGitHubUsername(profile.login)
            usernameDraft = profile.login
            rateSnapshot = await GitHubAPIService.shared.rateSnapshot()
            GBHaptics.success()
            syncFeedbackIsError = false
            syncFeedback = "验证成功！已加密绑定 @\(profile.login)（5000 次/时配额已生效）"
        } catch {
            KeychainTokenStore.deleteToken()
            hasSavedToken = false
            verifiedLogin = nil
            syncFeedbackIsError = true
            syncFeedback = "Token 校验失败：\(error.localizedDescription)"
        }
        isVerifyingToken = false
    }

    private func syncUserStars() async {
        isSyncingStars = true
        syncFeedback = nil
        do {
            let count = try await catalog.syncGitHubStars(username: usernameDraft, engagement: engagement)
            rateSnapshot = await GitHubAPIService.shared.rateSnapshot()
            GBHaptics.success()
            syncFeedbackIsError = false
            let targetLabel = engagement.githubUsername.isEmpty ? "当前授权账号" : "@\(engagement.githubUsername)"
            syncFeedback = "已同步 \(targetLabel) 的 \(count) 个 GitHub Star 仓库"
        } catch {
            syncFeedbackIsError = true
            syncFeedback = error.localizedDescription
        }
        isSyncingStars = false
    }
}
