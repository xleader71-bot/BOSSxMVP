import SwiftUI
import WebKit
import UIKit

// BOSS Tube by BOSSxMVP — original app. Video data via public Invidious instances.
// Not affiliated with YouTube/Google. Playback uses YouTube embed player.

let kAccent = Color(red: 0.10, green: 0.61, blue: 1.0)
let kBG = Color(red: 0.02, green: 0.03, blue: 0.07)
let kCard = Color(red: 0.06, green: 0.09, blue: 0.16)

// MARK: - Models
struct Video: Identifiable, Codable, Hashable {
    var videoId: String
    var title: String
    var author: String?
    var lengthSeconds: Int?
    var viewCount: Int?
    var publishedText: String?
    var videoThumbnails: [Thumb]?
    var id: String { videoId }
    var thumbURL: URL? {
        if let t = videoThumbnails?.first(where: { ($0.width ?? 0) >= 320 }) ?? videoThumbnails?.first,
           let u = t.url { return URL(string: u) }
        return URL(string: "https://i.ytimg.com/vi/\(videoId)/hqdefault.jpg")
    }
    var durationText: String {
        guard let s = lengthSeconds, s > 0 else { return "" }
        if s >= 3600 { return String(format: "%d:%02d:%02d", s/3600, (s%3600)/60, s%60) }
        return String(format: "%d:%02d", s/60, s%60)
    }
}
struct Thumb: Codable, Hashable { var url: String?; var width: Int?; var height: Int? }
struct VideoDetail: Codable { var recommendedVideos: [Video]? }

// MARK: - API
final class TubeAPI: ObservableObject {
    @Published var instance: String {
        didSet { UserDefaults.standard.set(instance, forKey: "BTInstance") }
    }
    @Published var status = ""
    static let fallbacks = ["https://yt.chocolatemoo53.com", "https://inv.nadeko.net",
                            "https://invidious.nerdvpn.de", "https://invidious.privacyredirect.com"]
    init() { instance = UserDefaults.standard.string(forKey: "BTInstance") ?? TubeAPI.fallbacks[0] }

    private func get<T: Decodable>(_ path: String, as type: T.Type) async throws -> T {
        var lastError: Error = URLError(.badServerResponse)
        var hosts = [instance] + TubeAPI.fallbacks.filter { $0 != instance }
        // refresh live instance list once in a while
        if let live = await liveInstances() { hosts += live.filter { !hosts.contains($0) } }
        for host in hosts {
            guard let url = URL(string: host + path) else { continue }
            do {
                var req = URLRequest(url: url); req.timeoutInterval = 12
                req.setValue("BOSS-Tube/1.0", forHTTPHeaderField: "User-Agent")
                let (data, resp) = try await URLSession.shared.data(for: req)
                guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else {
                    lastError = URLError(.badServerResponse); continue
                }
                let decoded = try JSONDecoder().decode(T.self, from: data)
                if host != instance { await MainActor.run { self.instance = host } }
                return decoded
            } catch { lastError = error; continue }
        }
        throw lastError
    }
    private func liveInstances() async -> [String]? {
        let key = "BTLiveInstances"; let tsKey = "BTLiveInstancesAt"
        if Date().timeIntervalSince1970 - UserDefaults.standard.double(forKey: tsKey) < 21600,
           let saved = UserDefaults.standard.stringArray(forKey: key) { return saved }
        guard let url = URL(string: "https://api.invidious.io/instances.json") else { return nil }
        do {
            var req = URLRequest(url: url); req.timeoutInterval = 8
            let (data, _) = try await URLSession.shared.data(for: req)
            let raw = try JSONSerialization.jsonObject(with: data) as? [[Any]] ?? []
            var out: [String] = []
            for entry in raw {
                if entry.count > 1, let info = entry[1] as? [String: Any],
                   (info["api"] as? Bool) == true, (info["type"] as? String) == "https",
                   let uri = info["uri"] as? String { out.append(uri) }
            }
            if !out.isEmpty {
                UserDefaults.standard.set(out, forKey: key)
                UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: tsKey)
            }
            return out
        } catch { return nil }
    }
    func trending() async throws -> [Video] { try await get("/api/v1/trending", as: [Video].self) }
    func search(_ q: String) async throws -> [Video] {
        let enc = q.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? q
        return try await get("/api/v1/search?q=\(enc)&type=video", as: [Video].self)
    }
    func related(_ id: String) async -> [Video] {
        (try? await get("/api/v1/videos/\(id)", as: VideoDetail.self))?.recommendedVideos ?? []
    }
}

// MARK: - Library store
final class Library: ObservableObject {
    @Published var favorites: [Video] = []
    @Published var history: [Video] = []
    init() {
        favorites = load("BTFavorites"); history = load("BTHistory")
    }
    private func load(_ k: String) -> [Video] {
        guard let d = UserDefaults.standard.data(forKey: k) else { return [] }
        return (try? JSONDecoder().decode([Video].self, from: d)) ?? []
    }
    private func save(_ v: [Video], _ k: String) {
        UserDefaults.standard.set(try? JSONEncoder().encode(v), forKey: k)
    }
    func isFav(_ v: Video) -> Bool { favorites.contains { $0.videoId == v.videoId } }
    func toggleFav(_ v: Video) {
        if isFav(v) { favorites.removeAll { $0.videoId == v.videoId } } else { favorites.insert(v, at: 0) }
        save(favorites, "BTFavorites")
    }
    func addHistory(_ v: Video) {
        history.removeAll { $0.videoId == v.videoId }
        history.insert(v, at: 0)
        if history.count > 60 { history = Array(history.prefix(60)) }
        save(history, "BTHistory")
    }
    func clearHistory() { history = []; save(history, "BTHistory") }
}

// MARK: - Key gate
final class KeyGate: ObservableObject {
    @Published var unlocked = false
    @Published var checking = true
    @Published var message = ""
    private let base = "https://bossxmvp-keys.bossxmvp.workers.dev"
    var storedKey: String { UserDefaults.standard.string(forKey: "WQBOSSStoredKey") ?? "" }
    var deviceId: String {
        if let d = UserDefaults.standard.string(forKey: "WQBOSSDeviceID") { return d }
        let d = UIDevice.current.identifierForVendor?.uuidString ?? UUID().uuidString
        UserDefaults.standard.set(d, forKey: "WQBOSSDeviceID"); return d
    }
    func checkOnLaunch() async {
        let key = storedKey
        if key.isEmpty { await MainActor.run { checking = false }; return }
        let ok = await validate(key: key, activate: false)
        await MainActor.run { unlocked = ok; checking = false }
    }
    func activate(key raw: String) async {
        let key = raw.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        await MainActor.run { message = "Checking key…" }
        let ok = await validate(key: key, activate: true)
        await MainActor.run {
            unlocked = ok
            if !ok && message.isEmpty { message = "Key not accepted. Check and try again." }
        }
    }
    private func validate(key: String, activate: Bool) async -> Bool {
        guard let url = URL(string: base + (activate ? "/api/activate" : "/api/validate")) else { return false }
        var req = URLRequest(url: url); req.httpMethod = "POST"; req.timeoutInterval = 15
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try? JSONSerialization.data(withJSONObject: ["key": key, "deviceId": deviceId])
        do {
            let (data, resp) = try await URLSession.shared.data(for: req)
            let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            if code == 200, (json["ok"] as? Bool) == true {
                UserDefaults.standard.set(key, forKey: "WQBOSSStoredKey")
                UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "WQBOSSLastValidated")
                if let exp = json["expiresAt"] as? Double {
                    UserDefaults.standard.set(exp, forKey: "WQBOSSExpiresAt")
                }
                await MainActor.run { message = "" }
                return true
            }
            let err = (json["error"] as? String) ?? "Key not accepted"
            await MainActor.run { message = err }
            return false
        } catch {
            // 72h offline grace after a successful check of the same key
            let last = UserDefaults.standard.double(forKey: "WQBOSSLastValidated")
            if storedKey == key, last > 0, Date().timeIntervalSince1970 - last < 72 * 3600 {
                await MainActor.run { message = "Offline — grace period active" }
                return true
            }
            await MainActor.run { message = "No connection. Check internet and try again." }
            return false
        }
    }
    func logout() {
        UserDefaults.standard.removeObject(forKey: "WQBOSSStoredKey")
        UserDefaults.standard.removeObject(forKey: "WQBOSSLastValidated")
        unlocked = false
    }
}

// MARK: - Views
struct BannerImage: View {
    var body: some View {
        if let path = Bundle.main.path(forResource: "BossBanner", ofType: "jpg"),
           let img = UIImage(contentsOfFile: path) {
            Image(uiImage: img).resizable().scaledToFill()
        } else {
            LinearGradient(colors: [kAccent.opacity(0.7), .black], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

struct KeyGateView: View {
    @EnvironmentObject var gate: KeyGate
    @State private var key = ""
    var body: some View {
        ZStack {
            kBG.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 18) {
                    Text("👑").font(.system(size: 54))
                    HStack(spacing: 0) {
                        Text("BOSS").font(.system(size: 40, weight: .black)).foregroundColor(.white)
                        Text(" Tube").font(.system(size: 40, weight: .black)).foregroundColor(kAccent)
                    }
                    Text("WATCH · SEARCH · ENJOY").font(.caption.bold()).foregroundColor(.gray)
                    BannerImage().frame(height: 150).clipped()
                        .cornerRadius(18).overlay(RoundedRectangle(cornerRadius: 18).stroke(kAccent, lineWidth: 1.5))
                    Text("ENTER YOUR KEY").font(.headline).foregroundColor(.white)
                    TextField("BOSS-XXXX-XXXX-XXXX-XXXX", text: $key)
                        .autocapitalization(.allCharacters).disableAutocorrection(true)
                        .padding().background(kCard).cornerRadius(14).foregroundColor(.white)
                        .overlay(RoundedRectangle(cornerRadius: 14).stroke(kAccent.opacity(0.6)))
                    Button {
                        Task { await gate.activate(key: key) }
                    } label: {
                        Text("Activate").font(.headline).frame(maxWidth: .infinity).padding()
                            .background(kAccent).foregroundColor(.white).cornerRadius(14)
                    }
                    if !gate.message.isEmpty {
                        Text(gate.message).font(.footnote).foregroundColor(.orange)
                            .multilineTextAlignment(.center)
                    }
                    Link("Get a key — TikTok @hxdi_012",
                         destination: URL(string: "https://www.tiktok.com/@hxdi_012")!)
                        .font(.footnote.bold()).foregroundColor(kAccent)
                    Text("1.5k per key · most premium").font(.caption).foregroundColor(.gray)
                }.padding(24)
            }
        }
    }
}

struct VideoRow: View {
    let video: Video
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ZStack(alignment: .bottomTrailing) {
                AsyncImage(url: video.thumbURL) { img in
                    img.resizable().scaledToFill()
                } placeholder: { kCard }
                .frame(height: 200).clipped().cornerRadius(14)
                if !video.durationText.isEmpty {
                    Text(video.durationText).font(.caption2.bold()).foregroundColor(.white)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Color.black.opacity(0.75)).cornerRadius(6).padding(8)
                }
            }
            Text(video.title).font(.subheadline.bold()).foregroundColor(.white).lineLimit(2)
            HStack(spacing: 6) {
                if let a = video.author { Text(a) }
                if let v = video.viewCount { Text("· \(v.formatted()) views") }
                if let p = video.publishedText { Text("· \(p)") }
            }.font(.caption).foregroundColor(.gray).lineLimit(1)
        }.padding(.vertical, 4)
    }
}

struct PlayerWebView: UIViewRepresentable {
    let videoId: String
    func makeUIView(context: Context) -> WKWebView {
        let cfg = WKWebViewConfiguration()
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        let web = WKWebView(frame: .zero, configuration: cfg)
        web.scrollView.isScrollEnabled = false
        web.isOpaque = false; web.backgroundColor = .black
        load(web)
        return web
    }
    func updateUIView(_ web: WKWebView, context: Context) {
        if web.url?.absoluteString.contains(videoId) != true { load(web) }
    }
    private func load(_ web: WKWebView) {
        let html = """
        <html><head><meta name="viewport" content="width=device-width,initial-scale=1">
        <style>body{margin:0;background:#000}iframe{width:100vw;height:100vh;border:0}</style></head>
        <body><iframe src="https://www.youtube-nocookie.com/embed/\(videoId)?autoplay=1&playsinline=1&rel=0"
        allow="autoplay; encrypted-media; picture-in-picture" allowfullscreen></iframe></body></html>
        """
        web.loadHTMLString(html, baseURL: URL(string: "https://www.youtube-nocookie.com"))
    }
}

struct PlayerView: View {
    let video: Video
    @EnvironmentObject var api: TubeAPI
    @EnvironmentObject var library: Library
    @State private var related: [Video] = []
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                PlayerWebView(videoId: video.videoId)
                    .aspectRatio(16/9, contentMode: .fit).background(Color.black)
                VStack(alignment: .leading, spacing: 10) {
                    Text(video.title).font(.headline).foregroundColor(.white)
                    if let a = video.author { Text(a).font(.subheadline).foregroundColor(.gray) }
                    HStack(spacing: 12) {
                        Button {
                            library.toggleFav(video)
                        } label: {
                            Label(library.isFav(video) ? "Saved" : "Save",
                                  systemImage: library.isFav(video) ? "heart.fill" : "heart")
                        }
                        ShareLink(item: URL(string: "https://youtu.be/\(video.videoId)")!) {
                            Label("Share", systemImage: "square.and.arrow.up")
                        }
                        Link(destination: URL(string: "https://youtu.be/\(video.videoId)")!) {
                            Label("YouTube", systemImage: "play.rectangle")
                        }
                    }.font(.subheadline.bold()).foregroundColor(kAccent)
                    if !related.isEmpty {
                        Text("Up next").font(.headline).foregroundColor(.white).padding(.top, 6)
                        ForEach(related) { v in
                            NavigationLink(destination: PlayerView(video: v)) { VideoRow(video: v) }
                        }
                    }
                }.padding(.horizontal)
            }
        }
        .background(kBG.ignoresSafeArea())
        .navigationTitle("BOSS Tube").navigationBarTitleDisplayMode(.inline)
        .task {
            library.addHistory(video)
            related = await api.related(video.videoId)
        }
    }
}

struct FeedView: View {
    @EnvironmentObject var api: TubeAPI
    @State private var videos: [Video] = []
    @State private var loading = true
    @State private var errorText = ""
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(spacing: 0) {
                        Text("👑 BOSS").font(.title.bold()).foregroundColor(.white)
                        Text(" Tube").font(.title.bold()).foregroundColor(kAccent)
                        Spacer()
                        Text("PREMIUM").font(.caption2.bold()).foregroundColor(.black)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background(kAccent).cornerRadius(8)
                    }
                    BannerImage().frame(height: 130).clipped().cornerRadius(16)
                        .overlay(RoundedRectangle(cornerRadius: 16).stroke(kAccent.opacity(0.7)))
                    Text("Trending now").font(.headline).foregroundColor(.white)
                    if loading { ProgressView().tint(kAccent).frame(maxWidth: .infinity).padding() }
                    if !errorText.isEmpty {
                        VStack(spacing: 10) {
                            Text(errorText).font(.footnote).foregroundColor(.orange)
                            Button("Try again") { Task { await load() } }
                                .font(.headline).foregroundColor(kAccent)
                        }.frame(maxWidth: .infinity).padding()
                    }
                    ForEach(videos) { v in
                        NavigationLink(destination: PlayerView(video: v)) { VideoRow(video: v) }
                    }
                }.padding()
            }
            .background(kBG.ignoresSafeArea())
            .navigationBarHidden(true)
            .refreshable { await load() }
            .task { if videos.isEmpty { await load() } }
        }
    }
    func load() async {
        loading = true; errorText = ""
        do { videos = try await api.trending() }
        catch { errorText = "Could not load videos. Instance may be down — pull to retry or change instance in Settings." }
        loading = false
    }
}

struct SearchView: View {
    @EnvironmentObject var api: TubeAPI
    @State private var query = ""
    @State private var results: [Video] = []
    @State private var loading = false
    @State private var errorText = ""
    let chips = ["phonk", "PUBG Mobile", "anime edit", "football highlights", "lofi", "gaming"]
    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                HStack {
                    TextField("Search videos…", text: $query)
                        .padding(12).background(kCard).cornerRadius(12).foregroundColor(.white)
                        .submitLabel(.search).onSubmit { Task { await run() } }
                    Button { Task { await run() } } label: {
                        Image(systemName: "magnifyingglass").font(.headline)
                            .padding(12).background(kAccent).foregroundColor(.white).cornerRadius(12)
                    }
                }.padding(.horizontal).padding(.top)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(chips, id: \.self) { c in
                            Button(c) { query = c; Task { await run() } }
                                .font(.caption.bold()).foregroundColor(.white)
                                .padding(.horizontal, 12).padding(.vertical, 7)
                                .background(kCard).cornerRadius(16)
                                .overlay(RoundedRectangle(cornerRadius: 16).stroke(kAccent.opacity(0.5)))
                        }
                    }.padding(.horizontal)
                }
                if loading { ProgressView().tint(kAccent) }
                if !errorText.isEmpty { Text(errorText).font(.footnote).foregroundColor(.orange).padding(.horizontal) }
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 14) {
                        ForEach(results) { v in
                            NavigationLink(destination: PlayerView(video: v)) { VideoRow(video: v) }
                        }
                    }.padding()
                }
            }
            .background(kBG.ignoresSafeArea())
            .navigationTitle("Search")
        }
    }
    func run() async {
        let q = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return }
        loading = true; errorText = ""
        do { results = try await api.search(q) }
        catch { errorText = "Search failed. Try again or change instance in Settings." }
        loading = false
    }
}

struct LibraryView: View {
    @EnvironmentObject var library: Library
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Saved").font(.headline).foregroundColor(.white)
                    if library.favorites.isEmpty {
                        Text("Tap Save on a video to keep it here.").font(.footnote).foregroundColor(.gray)
                    }
                    ForEach(library.favorites) { v in
                        NavigationLink(destination: PlayerView(video: v)) { VideoRow(video: v) }
                    }
                    HStack {
                        Text("History").font(.headline).foregroundColor(.white)
                        Spacer()
                        if !library.history.isEmpty {
                            Button("Clear") { library.clearHistory() }
                                .font(.footnote.bold()).foregroundColor(kAccent)
                        }
                    }
                    ForEach(library.history) { v in
                        NavigationLink(destination: PlayerView(video: v)) { VideoRow(video: v) }
                    }
                }.padding()
            }
            .background(kBG.ignoresSafeArea())
            .navigationTitle("Library")
        }
    }
}

struct SettingsView: View {
    @EnvironmentObject var api: TubeAPI
    @EnvironmentObject var gate: KeyGate
    @State private var custom = ""
    var body: some View {
        NavigationStack {
            Form {
                Section("Video server (Invidious instance)") {
                    Text(api.instance).font(.footnote).foregroundColor(.gray)
                    ForEach(TubeAPI.fallbacks, id: \.self) { host in
                        Button {
                            api.instance = host
                        } label: {
                            HStack {
                                Text(host).font(.footnote)
                                Spacer()
                                if api.instance == host {
                                    Image(systemName: "checkmark").foregroundColor(kAccent)
                                }
                            }
                        }
                    }
                    HStack {
                        TextField("https://your-instance.example", text: $custom)
                            .autocapitalization(.none).disableAutocorrection(true).font(.footnote)
                        Button("Use") {
                            let c = custom.trimmingCharacters(in: .whitespaces)
                            if c.hasPrefix("https://") { api.instance = c }
                        }.font(.footnote.bold())
                    }
                    Text("If videos stop loading, switch instance. BOSS Tube also auto-tries other instances.")
                        .font(.caption).foregroundColor(.gray)
                }
                Section("Key") {
                    Text(gate.storedKey.isEmpty ? "No key stored" : "Key active · device locked")
                        .font(.footnote)
                    Button("Change key / log out", role: .destructive) { gate.logout() }
                }
                Section("About") {
                    Text("👑 BOSS Tube by BOSSxMVP").font(.headline)
                    Link("TikTok @hxdi_012", destination: URL(string: "https://www.tiktok.com/@hxdi_012")!)
                    Text("Original app by BOSSxMVP. Video search/data via public Invidious instances; playback via YouTube embed player. Not affiliated with YouTube or Google. Unofficial clients can break when services change.")
                        .font(.caption).foregroundColor(.gray)
                    Text("Version 1.0 (1)").font(.caption).foregroundColor(.gray)
                }
            }
            .scrollContentBackground(.hidden)
            .background(kBG.ignoresSafeArea())
            .navigationTitle("Settings")
        }
    }
}

struct RootView: View {
    @EnvironmentObject var gate: KeyGate
    var body: some View {
        Group {
            if gate.checking {
                ZStack { kBG.ignoresSafeArea(); ProgressView().tint(kAccent) }
            } else if !gate.unlocked {
                KeyGateView()
            } else {
                TabView {
                    FeedView().tabItem { Label("Home", systemImage: "house.fill") }
                    SearchView().tabItem { Label("Search", systemImage: "magnifyingglass") }
                    LibraryView().tabItem { Label("Library", systemImage: "heart.fill") }
                    SettingsView().tabItem { Label("Settings", systemImage: "gearshape.fill") }
                }.tint(kAccent)
            }
        }
        .preferredColorScheme(.dark)
        .task { await gate.checkOnLaunch() }
    }
}

@main
struct BossTubeApp: App {
    @StateObject var gate = KeyGate()
    @StateObject var api = TubeAPI()
    @StateObject var library = Library()
    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(gate)
                .environmentObject(api)
                .environmentObject(library)
        }
    }
}
