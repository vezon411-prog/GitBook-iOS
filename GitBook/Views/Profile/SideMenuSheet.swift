import SwiftUI

/// Top-Left `≡` Quick Filter & Live GitHub Rate Quota Drawer
struct SideMenuSheet: View {
    @ObservedObject var catalog: CatalogCoordinator
    @ObservedObject var engagement: UserEngagementStore
    @Environment(\.dismiss) private var dismiss

    @State private var rateSnapshot: GitHubRateSnapshot?

    var body: some View {
        NavigationStack {
            List {
                Section("按编程语言筛选（作用于首页与热榜实时流）") {
                    let current = catalog.selectedLanguageFilter ?? "全部"
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                        ForEach(catalog.allAvailableLanguages(), id: \.self) { lang in
                            let selected = (current.caseInsensitiveCompare(lang) == .orderedSame)
                            Button {
                                GBHaptics.selection()
                                catalog.selectedLanguageFilter = (lang == "全部") ? nil : lang
                                dismiss()
                            } label: {
                                Text(lang)
                                    .font(.system(size: 13, weight: selected ? .semibold : .regular))
                                    .foregroundStyle(selected ? .white : GBTheme.primaryText)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 34)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(selected ? GBTheme.brandRed : GBTheme.pillTrack)
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("显示外观") {
                    Picker("主题模式", selection: $engagement.appearance) {
                        ForEach(AppearancePreference.allCases) { pref in
                            Text(pref.rawValue).tag(pref)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                Section("实时数据源状态") {
                    HStack {
                        Text("运行模式")
                        Spacer()
                        Text(rateSnapshot?.isAuthenticated == true ? "GitHub 已鉴权 (5000/h)" : "免登录实时直连 + 离线缓存")
                            .font(.system(size: 13))
                            .foregroundStyle(GBTheme.secondaryText)
                    }
                    if let cr = rateSnapshot?.coreRemaining, let cl = rateSnapshot?.coreLimit {
                        HStack {
                            Text("核心接口配额")
                            Spacer()
                            Text("\(cr) / \(cl)")
                                .font(.system(size: 13, design: .monospaced))
                                .foregroundStyle(GBTheme.secondaryText)
                        }
                    }
                    if let sr = rateSnapshot?.searchRemaining, let sl = rateSnapshot?.searchLimit {
                        HStack {
                            Text("搜索接口配额")
                            Spacer()
                            Text("\(sr) / \(sl)")
                                .font(.system(size: 13, design: .monospaced))
                                .foregroundStyle(GBTheme.secondaryText)
                        }
                    }
                    HStack {
                        Text("当前会话已加载仓库")
                        Spacer()
                        Text("\(catalog.catalogOrder.count) 个")
                            .font(.system(size: 13))
                            .foregroundStyle(GBTheme.secondaryText)
                    }
                }
            }
            .navigationTitle("GitBook 快捷筛选")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .foregroundStyle(GBTheme.brandRed)
                }
            }
            .task {
                rateSnapshot = await GitHubAPIService.shared.rateSnapshot()
            }
        }
    }
}
