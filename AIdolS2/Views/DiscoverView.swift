import SwiftUI

struct DiscoverView: View {
    @Binding var path: NavigationPath
    @EnvironmentObject private var model: AppModel
    @State private var tab = "推荐"
    @State private var topic = "全部"
    private let tabs = ["猫猫知识", "推荐", "关注"]
    private let topics = ["全部", "饮食", "健康", "护理", "行为"]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PageHeader(title: "发现", subtitle: "猫友动态与猫猫知识", showSearch: true, onSearch: { path.append(AppRoute.search) }, onNotes: { path.append(AppRoute.notifications) }, onPlus: { path.append(AppRoute.compose) })
            StatusBanner()
            HStack(spacing: 4) {
                ForEach(tabs, id: \.self) { item in
                    Button {
                        Haptics.tab()
                        withAnimation(.easeInOut(duration: 0.2)) {
                            tab = item
                        }
                    } label: {
                        Text(item)
                            .xmFont(13, tab == item ? .semibold : .medium)
                            .foregroundStyle(tab == item ? Color.white : Theme.ink)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 8)
                            .background(
                                tab == item ? Theme.brown : Color.clear,
                                in: Capsule()
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(Color.white.opacity(0.72), in: Capsule())
            .padding(.horizontal, 16)
            .padding(.bottom, 10)

            ScrollView {
                Group {
                    if tab == "猫猫知识" {
                        knowledge
                    } else if tab == "关注" {
                        followEmpty
                    } else {
                        feed
                    }
                }
                .id(tab)
                .padding(.bottom, 24)
                .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .scrollDismissesKeyboard(.interactively)
            .refreshable { await model.pullRefresh() }
        }
        .background(AppBackground())
        .onAppear {
            if let t = ProcessInfo.processInfo.environment["AIDOL_DISCOVER_TAB"], tabs.contains(t) {
                tab = t
            }
        }
    }

    private var followEmpty: some View {
        VStack(spacing: 8) {
            Text("还没有关注的铲屎官").xmFont(16, .semibold)
            Text("去「推荐」看看大家的小猫日常吧").xmFont(13, .regular).foregroundStyle(Theme.muted)
            Button {
                Haptics.tap()
                tab = "推荐"
            } label: {
                Text("去推荐逛逛")
                    .xmFont(14, .semibold)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Theme.brown, in: Capsule())
            }
            .buttonStyle(.plain)
            .padding(.top, 8)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 48)
    }

    private var knowledge: some View {
        let featured = AppCatalog.articles.first { $0.featured }
        let list = AppCatalog.articles.filter { !$0.featured && (topic == "全部" || $0.topic == topic) }
        return VStack(alignment: .leading, spacing: 16) {
            if let featured {
                Button {
                    Haptics.tap()
                    path.append(AppRoute.article(featured.id))
                } label: {
                    ZStack(alignment: .bottomLeading) {
                        WebImage(path: featured.cover)
                            .frame(height: 190)
                            .clipped()
                        LinearGradient(colors: [.clear, Color.black.opacity(0.55)], startPoint: .top, endPoint: .bottom)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("今日精选 · \(featured.topic)")
                                .xmFont(12, .semibold)
                                .foregroundStyle(.white)
                            Text(featured.title)
                                .xmFont(18, .bold)
                                .foregroundStyle(.white)
                                .multilineTextAlignment(.leading)
                            Text("\(featured.readMins) 分钟阅读 · \(featured.views) 阅读")
                                .xmFont(12, .regular)
                                .foregroundStyle(.white.opacity(0.85))
                        }
                        .padding(16)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: Theme.radiusLg, style: .continuous))
                }
                .buttonStyle(XMPressStyle())
                .padding(.horizontal, 16)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(topics, id: \.self) { item in
                        Button {
                            Haptics.tab()
                            topic = item
                        } label: {
                            Text(item)
                                .xmFont(13, topic == item ? .semibold : .medium)
                                .foregroundStyle(topic == item ? .white : Theme.ink)
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(topic == item ? Theme.brown : Color.white.opacity(0.8), in: Capsule())
                        }
                        .buttonStyle(XMPressStyle())
                    }
                }
                .padding(.horizontal, 16)
            }
            .accessibilityLabel("知识分类")
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("一分钟小贴士").xmFont(16, .bold)
                    Spacer()
                    Text("滑动查看").xmFont(12, .regular).foregroundStyle(Theme.muted)
                }
                .padding(.horizontal, 16)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(Array(AppCatalog.quickTips.enumerated()), id: \.offset) { _, tip in
                            HStack(spacing: 0) {
                                WebImage(path: tip.2)
                                    .frame(width: 72, height: 72)
                                    .clipped()
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(tip.0).xmFont(14, .semibold)
                                    Text(tip.1).xmFont(12, .regular).foregroundStyle(Theme.muted)
                                }
                                .padding(10)
                            }
                            .frame(width: 220, alignment: .leading)
                            .background(Theme.cream, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }
                    }
                    .padding(.horizontal, 16)
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(topic == "全部" ? "精选文章" : "\(topic)专题").xmFont(16, .bold)
                    Spacer()
                    Text("\(list.count) 篇").xmFont(12, .regular).foregroundStyle(Theme.muted)
                }
                ForEach(list) { article in
                    Button {
                        Haptics.tap()
                        path.append(AppRoute.article(article.id))
                    } label: {
                        HStack(spacing: 12) {
                            WebImage(path: article.cover)
                                .frame(width: 84, height: 84)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            VStack(alignment: .leading, spacing: 4) {
                                Text(article.topic).xmFont(11, .semibold).foregroundStyle(Theme.tan)
                                Text(article.title).xmFont(14.5, .semibold).foregroundStyle(Theme.ink).multilineTextAlignment(.leading)
                                Text(article.summary).xmFont(12, .regular).foregroundStyle(Theme.muted).lineLimit(2).multilineTextAlignment(.leading)
                                Text("\(article.author) · \(article.readMins) 分钟 · \(article.views)")
                                    .xmFont(11, .regular)
                                    .foregroundStyle(Theme.muted)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 16)
        }
    }

    private var feed: some View {
        VStack(spacing: 16) {
            if model.refreshing && model.posts.isEmpty {
                SkeletonBlock(height: 220, radius: 20).padding(.horizontal, 16)
                SkeletonBlock(height: 220, radius: 20).padding(.horizontal, 16)
            }
            ForEach(model.posts) { post in
                VStack(alignment: .leading, spacing: 0) {
                    ZStack(alignment: .topLeading) {
                        WebImage(path: post.image)
                            .frame(height: 220)
                            .clipped()
                            .accessibilityLabel(post.title)
                        HStack(spacing: 6) {
                            WebImage(path: post.avatar)
                                .frame(width: 22, height: 22)
                                .clipShape(Circle())
                            Text(post.user).xmFont(12, .semibold)
                        }
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.35), in: Capsule())
                        .padding(12)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text(post.title).xmFont(17, .bold)
                        Text(post.body).xmFont(14, .regular).foregroundStyle(Theme.soft)
                        Text(post.date).xmFont(12, .regular).foregroundStyle(Theme.muted)
                    }
                    .padding(14)
                    HStack {
                        actionButton(post.liked ? "heart.fill" : "heart", "\(post.likes)", "点赞", on: post.liked) {
                            model.toggleLike(post.id)
                        }
                        actionButton("bubble.right", "\(post.comments)", "评论", on: false) {}
                        actionButton(post.starred ? "star.fill" : "star", "", "收藏", on: post.starred) {
                            model.toggleStar(post.id)
                        }
                        Spacer()
                        actionButton("square.and.arrow.up", "", "分享", on: false) {}
                    }
                    .padding(.horizontal, 10)
                    .padding(.bottom, 10)
                }
                .background(Color.white.opacity(0.88), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .padding(.horizontal, 16)
            }
        }
    }

    private func actionButton(_ symbol: String, _ text: String, _ label: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: symbol).accessibilityHidden(true)
                if !text.isEmpty { Text(text).xmFont(12.5, .medium) }
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(on ? Theme.danger : Theme.soft)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
        }
        .buttonStyle(XMPressStyle())
        .accessibilityLabel(label)
    }
}
