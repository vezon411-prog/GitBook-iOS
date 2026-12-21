import SwiftUI

/// Screen 6: `我的` Tab — Guest-First ("不登录也能逛") + Optional Keychain GitHub Token & Browsing Footprint
struct ProfileView: View {
    @ObservedObject var catalog: CatalogCoordinator
    @ObservedObject var engagement: UserEngagementStore

    @State private var tokenDraft: String = ""
    @State private var hasSavedToken: Bool = false
    @State private var usernameDraft: String = ""
    @State private var syncFeedback: String?
    @State private var isSyncingStars = false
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
                    // Brand Identity & Guest Mode Card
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
                                Text(engagement.githubUsername.isEmpty ? "GitBook 本地探索者" : "@\(engagement.githubUsername)")
                                    .font(.system(size: 17, weight: .bold))
                                    .foregroundStyle(GBTheme.primaryText)
                                Text("不登录也能逛 · 收藏、喜欢与 GitHub Star 独立保存")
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

                    // Optional Public Username Star Sync & Keychain PAT Card
                    VStack(alignment: .leading, spacing: 12) {
                        Text("GitHub 连接（可选）")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundStyle(GBTheme.primaryText)

                        HStack(spacing: 8) {
                            TextField("输入公开 GitHub 用户名免密同步 Star", text: $usernameDraft)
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
                            .disabled(isSyncingStars || usernameDraft.trimmingCharacters(in: .whitespaces).isEmpty)
                        }

                        HStack(spacing: 8) {
                            SecureField(hasSavedToken ? "已加密保存在系统钥匙串（Keychain）" : "可选：填入 GitHub Token 提升至 5000 次/时", text: $tokenDraft)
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
                                    syncFeedback = "已从系统钥匙串安全移除 Token"
                                }
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(GBTheme.brandRed)
                            } else {
                                Button("保存") {
                                    if KeychainTokenStore.saveToken(tokenDraft) {
                                        tokenDraft = ""
                                        hasSavedToken = true
                                        GBHaptics.success()
                                        syncFeedback = "Token 已安全加密存入 iOS Keychain"
                                    }
                                }
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(GBTheme.brandRed)
                                .disabled(tokenDraft.trimmingCharacters(in: .whitespaces).isEmpty)
                            }
                        }

                        if let feedback = syncFeedback {
                            Text(feedback)
                                .font(.system(size: 12))
                                .foregroundStyle(GBTheme.brandRed)
                        }
                    }
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(GBTheme.cardSurface))

                    // Appearance & Offline Cache Controls
                    VStack(alignment: .leading, spacing: 12) {
                        Text("外观与缓存")
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundStyle(GBTheme.primaryText)

                        SegmentedPillBar(
                            items: AppearancePreference.allCases,
                            selection: $engagement.appearance,
                            titleProvider: { $0.rawValue }
                        )

                        Button {
                            Task {
                                await RemoteImageLoader.shared.clearAll()
                                await GitHubAPIService.shared.clearMemoryCaches()
                                GBHaptics.success()
                                syncFeedback = "已清空图片与接口临时缓存"
                            }
                        } label: {
                            HStack {
                                Label("清理图片与源码临时缓存", systemImage: "trash")
                                    .font(.system(size: 14))
                                    .foregroundStyle(GBTheme.primaryText)
                                Spacer()
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 12))
                                    .foregroundStyle(GBTheme.tertiaryText)
                            }
                            .padding(.top, 4)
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
                            ForEach(recentProjects.prefix(10)) { proj in
                                Button {
                                    selectedProject = proj
                                } label: {
                                    HStack(spacing: 10) {
                                        OwnerMiniAvatarView(owner: proj.owner, avatarURL: proj.ownerAvatarURL, size: 28)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(proj.fullName)
                                                .font(.system(size: 14, weight: .semibold))
                                                .foregroundStyle(GBTheme.primaryText)
                                            Text(proj.chineseHeadline)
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
                engagement: engagement
            )
        }
        .onAppear {
            usernameDraft = engagement.githubUsername
            hasSavedToken = (KeychainTokenStore.readToken() != nil)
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

    private func syncUserStars() async {
        isSyncingStars = true
        syncFeedback = nil
        do {
            let count = try await catalog.syncPublicUserStars(username: usernameDraft, engagement: engagement)
            GBHaptics.success()
            syncFeedback = "已同步 @\(engagement.githubUsername) 的 \(count) 个 GitHub Star 仓库"
        } catch {
            syncFeedback = error.localizedDescription
        }
        isSyncingStars = false
    }
}
