import SwiftUI

/// Top-Left `≡` Quick Filter & Appearance Drawer
struct SideMenuSheet: View {
    @ObservedObject var catalog: CatalogCoordinator
    @ObservedObject var engagement: UserEngagementStore
    @Environment(\.dismiss) private var dismiss

    @State private var rateLimitRemaining: Int?

    var body: some View {
        NavigationStack {
            List {
                Section("按编程语言筛选") {
                    let current = catalog.selectedLanguageFilter ?? "全部"
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 3), spacing: 8) {
                        ForEach(catalog.allAvailableLanguages(), id: \.self) { lang in
                            let selected = (current == lang)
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

                Section("数据源状态") {
                    HStack {
                        Text("运行模式")
                        Spacer()
                        Text(KeychainTokenStore.readToken() != nil ? "GitHub 已鉴权 (5000/h)" : "免登录直连 + 离线精选")
                            .font(.system(size: 13))
                            .foregroundStyle(GBTheme.secondaryText)
                    }
                    if let rem = rateLimitRemaining {
                        HStack {
                            Text("剩余实时配额")
                            Spacer()
                            Text("\(rem) 次")
                                .font(.system(size: 13, design: .monospaced))
                                .foregroundStyle(GBTheme.secondaryText)
                        }
                    }
                    HStack {
                        Text("本地已收录仓库")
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
                rateLimitRemaining = await GitHubAPIService.shared.lastRateLimitRemaining
            }
        }
    }
}
