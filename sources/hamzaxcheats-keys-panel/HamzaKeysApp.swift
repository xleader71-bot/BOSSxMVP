import SwiftUI
import UIKit

// HAMZAxCHEATS Keys v1.0 — Liquid Glass. Separate HAMZA key system.
let API = "https://hamzaxcheats-keys.bossxmvp.workers.dev"

// MARK: - Theme
enum T {
    static let neon = Color(red: 0.85, green: 0.15, blue: 1.0)
    static let cyan = Color(red: 0.20, green: 0.90, blue: 1.0)
    static let deep = Color(red: 0.22, green: 0.02, blue: 0.35)
    static let bg = Color(red: 0.008, green: 0.012, blue: 0.035)
    static let ink = Color.white
    static let sub = Color.white.opacity(0.55)
    static let faint = Color.white.opacity(0.35)
    static let grad = LinearGradient(colors: [cyan, neon, deep], startPoint: .topLeading, endPoint: .bottomTrailing)
    static let gradH = LinearGradient(colors: [neon, cyan], startPoint: .leading, endPoint: .trailing)
    static let border = LinearGradient(colors: [Color.white.opacity(0.35), neon.opacity(0.45), Color.white.opacity(0.06)],
                                       startPoint: .topLeading, endPoint: .bottomTrailing)
}

func haptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
    UIImpactFeedbackGenerator(style: style).impactOccurred()
}

// MARK: - Models (unchanged API shapes)
struct Device: Codable, Identifiable {
    var id: String?; var name: String?; var firstSeen: Double?; var lastSeen: Double?
    var ident: String { id ?? name ?? UUID().uuidString }
}
struct KeyRec: Codable, Identifiable {
    var key: String; var created: Double?; var durationDays: Int?; var maxDevices: Int?
    var devices: [Device]?; var revoked: Bool?; var note: String?; var expiresAt: Double?
    var price: Double?; var appTag: String?; var status: String?; var activatedAt: Double?
    var id: String { key }
}
struct Stats: Codable {
    var total: Int?; var active: Int?; var expired: Int?; var revoked: Int?; var unused: Int?
    var lifetime: Int?; var expiring7: Int?; var devices: Int?; var activatedToday: Int?
    var createdToday: Int?; var revenue: Double?
}
struct Settings: Codable { var price: Double?; var template: String? }
struct KeysResp: Codable { var ok: Bool; var keys: [KeyRec]?; var settings: Settings?; var stats: Stats?; var error: String? }
struct CreateResp: Codable { var ok: Bool; var keys: [String]?; var error: String? }
struct LogEvent: Codable, Identifiable { var t: Double?; var type: String?; var detail: String?; var id: String { "\(t ?? 0)-\(type ?? "")-\(detail ?? "")" } }
struct LogResp: Codable { var ok: Bool; var events: [LogEvent]?; var error: String? }
struct OkResp: Codable { var ok: Bool; var error: String? }

// MARK: - Store (unchanged endpoints/auth)
@MainActor final class Store: ObservableObject {
    // App token split into parts (Hadi-only app, never share IPA)
    let token: String = ["hkapp_454a12", "f6da74fe77a9", "a2cd1063555a", "466505acd31d", "1c3a77"].joined()
    @Published var keys: [KeyRec] = []
    @Published var stats: Stats? = nil
    @Published var settings: Settings? = nil
    @Published var events: [LogEvent] = []
    @Published var errorText = ""
    @Published var toast = ""
    @Published var loading = false
    @Published var loadedOnce = false

    func req(_ path: String, method: String = "GET", body: [String: Any]? = nil) async throws -> Data {
        var r = URLRequest(url: URL(string: API + path)!)
        r.httpMethod = method
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        if let body { r.httpBody = try JSONSerialization.data(withJSONObject: body) }
        let (data, _) = try await URLSession.shared.data(for: r)
        return data
    }
    func load() async {
        loading = true; defer { loading = false }
        do {
            let d = try await req("/api/admin/keys")
            let r = try JSONDecoder().decode(KeysResp.self, from: d)
            if r.ok { keys = r.keys ?? []; stats = r.stats; settings = r.settings; errorText = "" }
            else { errorText = r.error ?? "Error" }
        } catch { errorText = "No connection" }
        loadedOnce = true
    }
    func loadLog() async {
        if let d = try? await req("/api/admin/log"), let r = try? JSONDecoder().decode(LogResp.self, from: d) {
            events = r.events ?? []
        }
    }
    func showToast(_ msg: String) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { toast = msg }
        Task { try? await Task.sleep(nanoseconds: 2_200_000_000)
               withAnimation(.easeOut(duration: 0.3)) { if toast == msg { toast = "" } } }
    }
    func act(_ path: String, _ body: [String: Any], _ msg: String) async {
        do {
            let d = try await req(path, method: "POST", body: body)
            let r = try JSONDecoder().decode(OkResp.self, from: d)
            showToast(r.ok ? msg : (r.error ?? "Error"))
            if r.ok { haptic(.medium) }
        } catch { showToast("No connection") }
        await load()
    }
    func create(count: Int, days: Int?, devices: Int, price: Double, appTag: String, note: String) async -> [String] {
        var body: [String: Any] = ["count": count, "maxDevices": devices, "price": price, "appTag": appTag, "note": note]
        if let days { body["durationDays"] = days } else { body["durationDays"] = NSNull() }
        do {
            let d = try await req("/api/admin/create", method: "POST", body: body)
            let r = try JSONDecoder().decode(CreateResp.self, from: d)
            showToast(r.ok ? "Keys created ✅" : (r.error ?? "Error"))
            if r.ok { haptic(.medium) }
            await load()
            return r.keys ?? []
        } catch { showToast("No connection"); return [] }
    }
    func custMsg(_ k: String) -> String {
        (settings?.template ?? "Your HAMZAxCHEATS key: {key}").replacingOccurrences(of: "{key}", with: k)
    }
    func copy(_ s: String) { UIPasteboard.general.string = s; haptic(); showToast("Copied ✅") }
}

// MARK: - Helpers
func fmtDate(_ ts: Double?) -> String {
    guard let ts, ts > 0 else { return "—" }
    let f = DateFormatter(); f.dateStyle = .medium; f.timeStyle = .short
    return f.string(from: Date(timeIntervalSince1970: ts / 1000))
}
func daysLeft(_ k: KeyRec) -> String {
    if k.revoked == true { return "Revoked" }
    if let e = k.expiresAt {
        let d = Int((e - Date().timeIntervalSince1970 * 1000) / 86400000)
        return d < 0 ? "Expired" : "\(d)d left"
    }
    if let dd = k.durationDays { return "\(dd)d from activation" }
    return "Lifetime"
}
func statusColor(_ s: String?) -> Color {
    switch s {
    case "active": return Color(red: 0.25, green: 0.95, blue: 0.55)
    case "unused": return T.cyan
    case "expired": return Color(red: 1.0, green: 0.65, blue: 0.20)
    case "revoked": return Color(red: 1.0, green: 0.35, blue: 0.40)
    default: return .gray
    }
}
func statusIcon(_ s: String?) -> String {
    switch s {
    case "active": return "checkmark.circle.fill"
    case "unused": return "sparkles"
    case "expired": return "clock.badge.exclamationmark.fill"
    case "revoked": return "xmark.octagon.fill"
    default: return "key.fill"
    }
}

// MARK: - Glass design system
struct BackgroundView: View {
    @State private var drift = false
    var body: some View {
        ZStack {
            T.bg
            RadialGradient(colors: [T.neon.opacity(0.32), .clear], center: .topLeading, startRadius: 0, endRadius: 520)
            RadialGradient(colors: [T.cyan.opacity(0.16), .clear], center: .bottomTrailing, startRadius: 0, endRadius: 460)
            Circle().fill(T.neon.opacity(0.20)).frame(width: 260, height: 260).blur(radius: 90)
                .offset(x: drift ? -110 : -140, y: drift ? -300 : -260)
            Circle().fill(T.cyan.opacity(0.13)).frame(width: 220, height: 220).blur(radius: 90)
                .offset(x: drift ? 150 : 120, y: drift ? 330 : 290)
        }
        .ignoresSafeArea()
        .onAppear { withAnimation(.easeInOut(duration: 7).repeatForever(autoreverses: true)) { drift = true } }
    }
}

struct Glass: ViewModifier {
    var radius: CGFloat = 22
    var glow: Bool = false
    func body(content: Content) -> some View {
        content
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .background(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(LinearGradient(colors: [Color.white.opacity(0.09), T.neon.opacity(0.05), Color.clear],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            )
            .overlay(RoundedRectangle(cornerRadius: radius, style: .continuous).stroke(T.border, lineWidth: 1))
            .shadow(color: glow ? T.neon.opacity(0.35) : Color.black.opacity(0.35),
                    radius: glow ? 18 : 10, x: 0, y: glow ? 6 : 4)
    }
}
extension View { func glass(_ radius: CGFloat = 22, glow: Bool = false) -> some View { modifier(Glass(radius: radius, glow: glow)) } }

struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

struct Entrance: ViewModifier {
    var index: Int = 0
    @State private var shown = false
    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown ? 0 : 18)
            .scaleEffect(shown ? 1 : 0.97)
            .onAppear {
                withAnimation(.spring(response: 0.55, dampingFraction: 0.82)
                    .delay(Double(min(index, 10)) * 0.055)) { shown = true }
            }
    }
}
extension View { func entrance(_ i: Int = 0) -> some View { modifier(Entrance(index: i)) } }

struct ShimmerCard: View {
    @State private var phase: CGFloat = -1
    var body: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(Color.white.opacity(0.05))
            .frame(height: 92)
            .overlay(
                GeometryReader { g in
                    LinearGradient(colors: [.clear, T.neon.opacity(0.18), .clear],
                                   startPoint: .leading, endPoint: .trailing)
                        .frame(width: g.size.width * 0.6)
                        .offset(x: phase * g.size.width)
                }.clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            )
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(Color.white.opacity(0.08)))
            .onAppear { withAnimation(.easeInOut(duration: 1.3).repeatForever(autoreverses: false)) { phase = 1.6 } }
    }
}

struct EmptyState: View {
    var icon: String; var title: String; var subtitle: String
    var body: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle().fill(T.neon.opacity(0.14)).frame(width: 84, height: 84)
                Circle().stroke(T.border, lineWidth: 1).frame(width: 84, height: 84)
                Image(systemName: icon).font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(T.gradH)
            }
            Text(title).font(.headline).foregroundColor(.white)
            Text(subtitle).font(.subheadline).foregroundColor(T.sub).multilineTextAlignment(.center)
        }.frame(maxWidth: .infinity).padding(.vertical, 44).padding(.horizontal, 24).glass(26)
    }
}

struct BrandHeader: View {
    var subtitle: String
    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 15, style: .continuous).fill(T.grad)
                    .frame(width: 50, height: 50)
                    .shadow(color: T.neon.opacity(0.55), radius: 14, y: 5)
                Image(systemName: "bolt.fill").font(.system(size: 23, weight: .bold)).foregroundColor(.white)
            }
            VStack(alignment: .leading, spacing: 1) {
                (Text("HAMZA").foregroundColor(.white) + Text("xCHEATS").foregroundColor(T.cyan))
                    .font(.system(size: 24, weight: .heavy, design: .rounded).italic())
                Text(subtitle).font(.caption.weight(.semibold)).foregroundColor(T.sub).tracking(2.5)
            }
            Spacer()
        }
    }
}

// MARK: - Dashboard
struct StatGlass: View {
    var icon: String; var value: String; var label: String; var tint: Color = T.cyan
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                Circle().fill(tint.opacity(0.16)).frame(width: 38, height: 38)
                Image(systemName: icon).font(.system(size: 16, weight: .bold)).foregroundColor(tint)
            }
            Text(value).font(.system(size: 27, weight: .heavy, design: .rounded)).foregroundColor(.white)
                .contentTransition(.numericText())
            Text(label).font(.caption.weight(.medium)).foregroundColor(T.sub)
        }
        .frame(maxWidth: .infinity, alignment: .leading).padding(16).glass(22)
    }
}

struct DashboardView: View {
    @EnvironmentObject var store: Store
    @State private var pulse = false
    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                BrandHeader(subtitle: "KEY PANEL · V2").entrance(0)

                // Hero
                ZStack(alignment: .bottomLeading) {
                    if let img = UIImage(named: "HamzaBanner") {
                        Image(uiImage: img).resizable().scaledToFill().frame(height: 168)
                            .clipped()
                    } else {
                        Rectangle().fill(T.grad).frame(height: 168)
                    }
                    LinearGradient(colors: [.clear, Color.black.opacity(0.78)],
                                   startPoint: .center, endPoint: .bottom)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("PREMIUM KEY SYSTEM").font(.caption2.weight(.heavy)).tracking(3)
                            .foregroundColor(T.cyan)
                        Text("Welcome back, Hamza ⚡").font(.title3.weight(.heavy)).foregroundColor(.white)
                        if let s = store.stats {
                            Text("\(s.active ?? 0) active · \(s.total ?? 0) total keys")
                                .font(.subheadline).foregroundColor(.white.opacity(0.8))
                        }
                    }.padding(18)
                }
                .frame(height: 168).clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 28, style: .continuous).stroke(T.border, lineWidth: 1))
                .shadow(color: T.neon.opacity(0.35), radius: 22, y: 10)
                .entrance(1)

                if !store.errorText.isEmpty {
                    HStack(spacing: 10) {
                        Image(systemName: "wifi.exclamationmark").foregroundColor(.orange)
                        Text(store.errorText).foregroundColor(.white).font(.subheadline)
                        Spacer()
                        Button("Retry") { Task { await store.load() } }.font(.subheadline.bold()).foregroundColor(T.cyan)
                    }.padding(14).glass(18).entrance(2)
                }

                if let s = store.stats {
                    // Revenue hero card
                    HStack(spacing: 14) {
                        ZStack {
                            Circle().fill(T.grad).frame(width: 56, height: 56)
                                .shadow(color: T.neon.opacity(pulse ? 0.8 : 0.35), radius: pulse ? 18 : 8)
                            Image(systemName: "banknote.fill").font(.system(size: 24, weight: .bold)).foregroundColor(.white)
                        }
                        VStack(alignment: .leading, spacing: 2) {
                            Text("EST. REVENUE").font(.caption2.weight(.heavy)).tracking(2.5).foregroundColor(T.sub)
                            Text(NumberFormatter.localizedString(from: NSNumber(value: s.revenue ?? 0), number: .decimal))
                                .font(.system(size: 32, weight: .heavy, design: .rounded)).foregroundColor(.white)
                                .contentTransition(.numericText())
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text("+\(s.createdToday ?? 0)").font(.headline).foregroundColor(T.cyan)
                            Text("created today").font(.caption2).foregroundColor(T.sub)
                            Text("+\(s.activatedToday ?? 0)").font(.headline).foregroundColor(Color(red: 0.25, green: 0.95, blue: 0.55))
                            Text("activated today").font(.caption2).foregroundColor(T.sub)
                        }
                    }.padding(18).glass(26, glow: true).entrance(2)
                    .onAppear { withAnimation(.easeInOut(duration: 1.6).repeatForever(autoreverses: true)) { pulse = true } }

                    if (s.expiring7 ?? 0) > 0 {
                        HStack(spacing: 12) {
                            Image(systemName: "clock.badge.exclamationmark.fill")
                                .font(.title3).foregroundColor(.orange)
                            VStack(alignment: .leading, spacing: 1) {
                                Text("\(s.expiring7 ?? 0) key(s) expiring in 7 days").font(.subheadline.bold()).foregroundColor(.white)
                                Text("Extend them before customers lose access").font(.caption).foregroundColor(T.sub)
                            }
                            Spacer()
                        }.padding(16).glass(22).entrance(3)
                    }

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        StatGlass(icon: "key.fill", value: "\(s.total ?? 0)", label: "Total keys").entrance(3)
                        StatGlass(icon: "checkmark.circle.fill", value: "\(s.active ?? 0)", label: "Active",
                                  tint: Color(red: 0.25, green: 0.95, blue: 0.55)).entrance(4)
                        StatGlass(icon: "sparkles", value: "\(s.unused ?? 0)", label: "Unused").entrance(5)
                        StatGlass(icon: "infinity", value: "\(s.lifetime ?? 0)", label: "Lifetime").entrance(6)
                        StatGlass(icon: "clock.fill", value: "\(s.expired ?? 0)", label: "Expired",
                                  tint: Color(red: 1.0, green: 0.65, blue: 0.20)).entrance(7)
                        StatGlass(icon: "xmark.octagon.fill", value: "\(s.revoked ?? 0)", label: "Revoked",
                                  tint: Color(red: 1.0, green: 0.35, blue: 0.40)).entrance(8)
                        StatGlass(icon: "iphone", value: "\(s.devices ?? 0)", label: "Devices").entrance(9)
                        StatGlass(icon: "calendar.badge.clock", value: "\(s.expiring7 ?? 0)", label: "Expiring 7d",
                                  tint: Color(red: 1.0, green: 0.65, blue: 0.20)).entrance(10)
                    }
                } else if store.loading || !store.loadedOnce {
                    VStack(spacing: 12) { ShimmerCard(); ShimmerCard(); ShimmerCard() }
                }

                // Settings section (nav stays exactly 4 tabs)
                VStack(alignment: .leading, spacing: 12) {
                    Label("Settings", systemImage: "gearshape.fill")
                        .font(.headline).foregroundColor(.white)
                    HStack {
                        Text("Default key price").foregroundColor(T.sub).font(.subheadline)
                        Spacer()
                        Text("\(Int(store.settings?.price ?? 1500))").font(.subheadline.bold()).foregroundColor(T.cyan)
                    }
                    Divider().background(Color.white.opacity(0.1))
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Customer message").foregroundColor(T.sub).font(.subheadline)
                        Text(store.settings?.template ?? "Your HAMZAxCHEATS key: {key}")
                            .font(.caption).foregroundColor(.white.opacity(0.75))
                            .lineLimit(3)
                    }
                    Divider().background(Color.white.opacity(0.1))
                    HStack {
                        Text("HAMZAxCHEATS Keys").foregroundColor(T.sub).font(.subheadline)
                        Spacer()
                        Text("v1.0 · HAMZAxCHEATS ⚡").font(.subheadline.bold()).foregroundColor(.white)
                    }
                }.padding(18).glass(26).entrance(10)

                Button { haptic(); Task { await store.load() } } label: {
                    HStack(spacing: 8) {
                        if store.loading { ProgressView().tint(.white) }
                        Image(systemName: "arrow.clockwise").font(.headline)
                        Text("Refresh").font(.headline)
                    }
                    .foregroundColor(.white).frame(maxWidth: .infinity).padding(.vertical, 16)
                    .background(T.gradH, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .shadow(color: T.neon.opacity(0.5), radius: 16, y: 7)
                }.buttonStyle(PressStyle()).entrance(10)
            }
            .padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 118)
        }
        .refreshable { await store.load() }
    }
}

// MARK: - Keys
struct StatusPill: View {
    var status: String?
    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(statusColor(status)).frame(width: 7, height: 7)
                .shadow(color: statusColor(status), radius: 5)
            Text((status ?? "—").capitalized).font(.caption2.weight(.heavy)).tracking(0.6)
        }
        .foregroundColor(statusColor(status))
        .padding(.horizontal, 10).padding(.vertical, 5)
        .background(statusColor(status).opacity(0.13), in: Capsule())
        .overlay(Capsule().stroke(statusColor(status).opacity(0.4), lineWidth: 1))
    }
}

struct KeyCard: View {
    var k: KeyRec
    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(LinearGradient(colors: [statusColor(k.status).opacity(0.28), T.neon.opacity(0.10)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 52, height: 52)
                Image(systemName: statusIcon(k.status)).font(.system(size: 21, weight: .bold))
                    .foregroundColor(statusColor(k.status))
            }
            VStack(alignment: .leading, spacing: 5) {
                Text(k.key).font(.system(size: 15, weight: .bold, design: .monospaced))
                    .foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.75)
                HStack(spacing: 8) {
                    StatusPill(status: k.status)
                    Label(daysLeft(k), systemImage: "clock")
                        .font(.caption.weight(.medium)).foregroundColor(T.sub)
                }
                HStack(spacing: 10) {
                    if let note = k.note, !note.isEmpty {
                        Label(note, systemImage: "person.fill").lineLimit(1)
                    }
                    Label("\(k.devices?.count ?? 0)/\(k.maxDevices ?? 1)", systemImage: "iphone")
                    if let tag = k.appTag, !tag.isEmpty {
                        Label(tag.capitalized, systemImage: "app.fill")
                    }
                }.font(.caption).foregroundColor(T.faint)
            }
            Spacer(minLength: 4)
            Image(systemName: "chevron.right").font(.caption.weight(.heavy)).foregroundColor(T.faint)
        }
        .padding(16).glass(24)
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

struct KeysView: View {
    @EnvironmentObject var store: Store
    @State private var search = ""
    @State private var filter = "all"
    @Namespace private var pillNS
    let filters: [(String, String)] = [("all", "All"), ("active", "Active"), ("unused", "Unused"),
                                       ("expired", "Expired"), ("revoked", "Revoked")]
    var filtered: [KeyRec] {
        store.keys.filter { k in
            (filter == "all" || k.status == filter) &&
            (search.isEmpty || k.key.lowercased().contains(search.lowercased())
             || (k.note ?? "").lowercased().contains(search.lowercased()))
        }
    }
    func count(_ f: String) -> Int { f == "all" ? store.keys.count : store.keys.filter { $0.status == f }.count }

    var body: some View {
        NavigationStack {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Keys").font(.system(size: 34, weight: .heavy, design: .rounded)).foregroundColor(.white)
                            Text("Manage every HAMZAxCHEATS key").font(.subheadline).foregroundColor(T.sub)
                        }
                        Spacer()
                        VStack(spacing: 0) {
                            Text("\(filtered.count)").font(.system(size: 26, weight: .heavy, design: .rounded))
                                .foregroundStyle(T.gradH).contentTransition(.numericText())
                            Text("KEYS").font(.caption2.weight(.heavy)).tracking(2).foregroundColor(T.sub)
                        }
                        .padding(.horizontal, 16).padding(.vertical, 9).glass(18, glow: true)
                    }.entrance(0)

                    // Glass search
                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass").foregroundColor(T.cyan).font(.headline)
                        TextField("Search key or customer…", text: $search)
                            .foregroundColor(.white).autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                        if !search.isEmpty {
                            Button { withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { search = "" } } label: {
                                Image(systemName: "xmark.circle.fill").foregroundColor(T.faint)
                            }.buttonStyle(PressStyle())
                        }
                    }
                    .padding(.horizontal, 16).padding(.vertical, 14).glass(20).entrance(1)

                    // Animated filter pills
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 9) {
                            ForEach(filters, id: \.0) { f in
                                Button {
                                    haptic()
                                    withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) { filter = f.0 }
                                } label: {
                                    HStack(spacing: 6) {
                                        Text(f.1).font(.subheadline.weight(.bold))
                                        Text("\(count(f.0))").font(.caption2.weight(.heavy))
                                            .padding(.horizontal, 7).padding(.vertical, 2)
                                            .background(Color.white.opacity(filter == f.0 ? 0.25 : 0.10), in: Capsule())
                                    }
                                    .foregroundColor(filter == f.0 ? .white : T.sub)
                                    .padding(.horizontal, 16).padding(.vertical, 11)
                                    .background {
                                        if filter == f.0 {
                                            Capsule().fill(T.gradH)
                                                .matchedGeometryEffect(id: "filterPill", in: pillNS)
                                                .shadow(color: T.neon.opacity(0.55), radius: 12, y: 5)
                                        } else {
                                            Capsule().fill(.ultraThinMaterial)
                                                .overlay(Capsule().stroke(Color.white.opacity(0.14), lineWidth: 1))
                                        }
                                    }
                                }.buttonStyle(PressStyle())
                            }
                        }.padding(.vertical, 4)
                    }.entrance(2)

                    if store.loading && !store.loadedOnce {
                        VStack(spacing: 12) { ShimmerCard(); ShimmerCard(); ShimmerCard(); ShimmerCard() }
                    } else if filtered.isEmpty {
                        EmptyState(icon: "key.slash",
                                   title: search.isEmpty ? "No \(filter == "all" ? "" : filter) keys" : "Nothing found",
                                   subtitle: search.isEmpty ? "Create a key and it will shine here ✨"
                                                            : "Try a different search or filter")
                            .entrance(3)
                    } else {
                        LazyVStack(spacing: 12) {
                            ForEach(Array(filtered.enumerated()), id: \.element.id) { i, k in
                                NavigationLink(destination: KeyDetail(k: k)) { KeyCard(k: k) }
                                    .buttonStyle(PressStyle())
                                    .entrance(i + 3)
                                    .transition(.asymmetric(
                                        insertion: .opacity.combined(with: .move(edge: .bottom)),
                                        removal: .opacity))
                            }
                        }
                        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: filter)
                        .animation(.spring(response: 0.5, dampingFraction: 0.85), value: search)
                    }
                }
                .padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 118)
            }
            .background(Color.clear)
            .toolbar(.hidden, for: .navigationBar)
            .refreshable { await store.load() }
        }
    }
}

// MARK: - Key detail
struct ActionGlass: View {
    var icon: String; var title: String; var tint: Color = T.cyan
    var action: () -> Void
    var body: some View {
        Button { haptic(); action() } label: {
            VStack(spacing: 7) {
                Image(systemName: icon).font(.system(size: 19, weight: .bold)).foregroundColor(tint)
                Text(title).font(.caption.weight(.bold)).foregroundColor(.white)
                    .multilineTextAlignment(.center).lineLimit(2)
            }
            .frame(maxWidth: .infinity).padding(.vertical, 15).glass(20)
        }.buttonStyle(PressStyle())
    }
}

struct InfoRow: View {
    var icon: String; var label: String; var value: String
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.subheadline.weight(.bold)).foregroundColor(T.cyan)
                .frame(width: 30, height: 30)
                .background(T.neon.opacity(0.13), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            Text(label).font(.subheadline).foregroundColor(T.sub)
            Spacer()
            Text(value).font(.subheadline.weight(.semibold)).foregroundColor(.white)
                .multilineTextAlignment(.trailing)
        }
    }
}

struct KeyDetail: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    var k: KeyRec
    @State private var note = ""
    @State private var confirmDelete = false
    // Always show freshest copy from store
    var live: KeyRec { store.keys.first(where: { $0.key == k.key }) ?? k }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 16) {
                // Hero key card
                VStack(spacing: 14) {
                    ZStack {
                        Circle().fill(T.grad).frame(width: 72, height: 72)
                            .shadow(color: T.neon.opacity(0.6), radius: 20, y: 8)
                        Image(systemName: "key.fill").font(.system(size: 32, weight: .bold)).foregroundColor(.white)
                    }
                    Text(live.key)
                        .font(.system(size: 19, weight: .heavy, design: .monospaced))
                        .foregroundColor(.white).multilineTextAlignment(.center)
                        .textSelection(.enabled).minimumScaleFactor(0.7).lineLimit(2)
                    HStack(spacing: 10) {
                        StatusPill(status: live.status)
                        Label(daysLeft(live), systemImage: "clock")
                            .font(.caption.weight(.bold)).foregroundColor(T.cyan)
                            .padding(.horizontal, 10).padding(.vertical, 5)
                            .background(T.neon.opacity(0.13), in: Capsule())
                            .overlay(Capsule().stroke(T.neon.opacity(0.4), lineWidth: 1))
                    }
                }
                .frame(maxWidth: .infinity).padding(.vertical, 26).padding(.horizontal, 18)
                .glass(30, glow: true).entrance(0)

                // Quick actions
                HStack(spacing: 12) {
                    ActionGlass(icon: "doc.on.doc.fill", title: "Copy key") { store.copy(live.key) }
                    ActionGlass(icon: "message.fill", title: "Customer msg") { store.copy(store.custMsg(live.key)) }
                    ShareLink(item: store.custMsg(live.key)) {
                        VStack(spacing: 7) {
                            Image(systemName: "square.and.arrow.up.fill")
                                .font(.system(size: 19, weight: .bold)).foregroundColor(T.cyan)
                            Text("Share").font(.caption.weight(.bold)).foregroundColor(.white)
                        }
                        .frame(maxWidth: .infinity).padding(.vertical, 15).glass(20)
                    }.buttonStyle(PressStyle())
                }.entrance(1)

                // Info
                VStack(spacing: 14) {
                    InfoRow(icon: "person.fill", label: "Customer", value: (live.note ?? "").isEmpty ? "—" : live.note!)
                    Divider().background(Color.white.opacity(0.08))
                    InfoRow(icon: "app.fill", label: "App", value: (live.appTag ?? "both").capitalized)
                    Divider().background(Color.white.opacity(0.08))
                    InfoRow(icon: "banknote.fill", label: "Price", value: "\(Int(live.price ?? 0))")
                    Divider().background(Color.white.opacity(0.08))
                    InfoRow(icon: "iphone", label: "Devices", value: "\(live.devices?.count ?? 0) / \(live.maxDevices ?? 1)")
                    Divider().background(Color.white.opacity(0.08))
                    InfoRow(icon: "calendar", label: "Created", value: fmtDate(live.created))
                    Divider().background(Color.white.opacity(0.08))
                    InfoRow(icon: "hourglass", label: "Expires",
                            value: live.expiresAt != nil ? fmtDate(live.expiresAt) : daysLeft(live))
                    if let devs = live.devices, !devs.isEmpty {
                        Divider().background(Color.white.opacity(0.08))
                        ForEach(devs, id: \.ident) { d in
                            InfoRow(icon: "iphone.gen3", label: d.name ?? "Device",
                                    value: fmtDate(d.lastSeen ?? d.firstSeen))
                        }
                    }
                }.padding(18).glass(26).entrance(2)

                // Extend
                VStack(alignment: .leading, spacing: 12) {
                    Label("Extend key", systemImage: "plus.circle.fill").font(.headline).foregroundColor(.white)
                    HStack(spacing: 10) {
                        ForEach([1, 7, 30], id: \.self) { d in
                            Button { Task { await store.act("/api/admin/extend", ["key": live.key, "days": d], "Extended +\(d)d ✅") } } label: {
                                Text("+\(d) days").font(.subheadline.weight(.heavy)).foregroundColor(.white)
                                    .frame(maxWidth: .infinity).padding(.vertical, 13)
                                    .background(T.gradH, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .shadow(color: T.neon.opacity(0.4), radius: 10, y: 5)
                            }.buttonStyle(PressStyle())
                        }
                    }
                }.padding(18).glass(26).entrance(3)

                // Manage
                HStack(spacing: 12) {
                    ActionGlass(icon: live.revoked == true ? "arrow.uturn.backward.circle.fill" : "xmark.octagon.fill",
                                title: live.revoked == true ? "Restore" : "Revoke",
                                tint: live.revoked == true ? Color(red: 0.25, green: 0.95, blue: 0.55)
                                                           : Color(red: 1.0, green: 0.65, blue: 0.20)) {
                        Task { await store.act("/api/admin/revoke", ["key": live.key], "Done ✅") }
                    }
                    ActionGlass(icon: "iphone.slash", title: "Reset devices",
                                tint: Color(red: 1.0, green: 0.65, blue: 0.20)) {
                        Task { await store.act("/api/admin/reset-devices", ["key": live.key], "Devices reset ✅") }
                    }
                }.entrance(4)

                // Edit note
                VStack(alignment: .leading, spacing: 12) {
                    Label("Customer note", systemImage: "pencil").font(.headline).foregroundColor(.white)
                    HStack(spacing: 10) {
                        TextField("Customer name…", text: $note).foregroundColor(.white)
                            .padding(.horizontal, 14).padding(.vertical, 13).glass(16)
                        Button { Task { await store.act("/api/admin/update", ["key": live.key, "note": note], "Saved ✅") } } label: {
                            Text("Save").font(.subheadline.weight(.heavy)).foregroundColor(.white)
                                .padding(.horizontal, 20).padding(.vertical, 13)
                                .background(T.gradH, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                        }.buttonStyle(PressStyle())
                    }
                }.padding(18).glass(26).entrance(5)

                Button(role: .destructive) { haptic(.medium); confirmDelete = true } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "trash.fill")
                        Text("Delete key").font(.headline)
                    }
                    .foregroundColor(Color(red: 1.0, green: 0.40, blue: 0.45))
                    .frame(maxWidth: .infinity).padding(.vertical, 16)
                    .background(Color.red.opacity(0.12), in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 20, style: .continuous)
                        .stroke(Color.red.opacity(0.4), lineWidth: 1))
                }.buttonStyle(PressStyle()).entrance(6)
                .confirmationDialog("Delete this key forever?", isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button("Delete forever", role: .destructive) {
                        Task { await store.act("/api/admin/delete", ["key": live.key], "Deleted ✅"); dismiss() }
                    }
                    Button("Cancel", role: .cancel) {}
                } message: { Text("The customer will lose access immediately.") }
            }
            .padding(.horizontal, 18).padding(.top, 8).padding(.bottom, 40)
        }
        .background(BackgroundView())
        .navigationTitle("Key Details")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .onAppear { note = k.note ?? "" }
    }
}

// MARK: - Create
struct ChipSelector: View {
    var options: [(Int, String)]
    @Binding var selection: Int
    @Namespace private var ns
    var body: some View {
        HStack(spacing: 8) {
            ForEach(options, id: \.0) { o in
                Button {
                    haptic()
                    withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) { selection = o.0 }
                } label: {
                    Text(o.1).font(.subheadline.weight(.bold))
                        .foregroundColor(selection == o.0 ? .white : T.sub)
                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                        .background {
                            if selection == o.0 {
                                RoundedRectangle(cornerRadius: 15, style: .continuous).fill(T.gradH)
                                    .matchedGeometryEffect(id: "chip", in: ns)
                                    .shadow(color: T.neon.opacity(0.5), radius: 10, y: 4)
                            } else {
                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                    .fill(Color.white.opacity(0.05))
                                    .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous)
                                        .stroke(Color.white.opacity(0.10), lineWidth: 1))
                            }
                        }
                }.buttonStyle(PressStyle())
            }
        }
    }
}

struct GlassStepper: View {
    var icon: String; var label: String
    @Binding var value: Int
    var range: ClosedRange<Int>
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundColor(T.cyan).font(.headline)
                .frame(width: 36, height: 36)
                .background(T.neon.opacity(0.13), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
            Text(label).font(.subheadline.weight(.semibold)).foregroundColor(.white)
            Spacer()
            Button { if value > range.lowerBound { haptic(); withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { value -= 1 } } } label: {
                Image(systemName: "minus").font(.headline.weight(.heavy)).foregroundColor(.white)
                    .frame(width: 38, height: 38).background(Color.white.opacity(0.08), in: Circle())
            }.buttonStyle(PressStyle())
            Text("\(value)").font(.system(size: 20, weight: .heavy, design: .rounded)).foregroundColor(.white)
                .frame(minWidth: 34).contentTransition(.numericText())
            Button { if value < range.upperBound { haptic(); withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { value += 1 } } } label: {
                Image(systemName: "plus").font(.headline.weight(.heavy)).foregroundColor(.white)
                    .frame(width: 38, height: 38).background(T.gradH, in: Circle())
                    .shadow(color: T.neon.opacity(0.5), radius: 8, y: 3)
            }.buttonStyle(PressStyle())
        }
    }
}

struct CreateView: View {
    @EnvironmentObject var store: Store
    @State private var count = 1
    @State private var preset = 30
    @State private var devices = 1
    @State private var price = "1500"
    @State private var appTag = "both"
    @State private var note = ""
    @State private var created: [String] = []
    @State private var creating = false
    @Namespace private var tagNS
    let tags: [(String, String)] = [("app", "App"), ("signer", "Signer"), ("both", "Both")]

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Create").font(.system(size: 34, weight: .heavy, design: .rounded)).foregroundColor(.white)
                    Text("New premium keys in seconds").font(.subheadline).foregroundColor(T.sub)
                }.entrance(0)

                VStack(spacing: 18) {
                    GlassStepper(icon: "key.fill", label: "How many keys", value: $count, range: 1...100)
                    Divider().background(Color.white.opacity(0.08))
                    VStack(alignment: .leading, spacing: 10) {
                        Label("Duration", systemImage: "calendar").font(.subheadline.weight(.semibold)).foregroundColor(.white)
                        ChipSelector(options: [(1, "1d"), (7, "7d"), (30, "30d"), (90, "90d"), (0, "∞ Life")],
                                     selection: $preset)
                    }
                    Divider().background(Color.white.opacity(0.08))
                    GlassStepper(icon: "iphone", label: "Devices per key", value: $devices, range: 1...10)
                }.padding(18).glass(28).entrance(1)

                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        Label("App", systemImage: "app.fill").font(.subheadline.weight(.semibold)).foregroundColor(.white)
                        HStack(spacing: 8) {
                            ForEach(tags, id: \.0) { t in
                                Button {
                                    haptic()
                                    withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) { appTag = t.0 }
                                } label: {
                                    Text(t.1).font(.subheadline.weight(.bold))
                                        .foregroundColor(appTag == t.0 ? .white : T.sub)
                                        .frame(maxWidth: .infinity).padding(.vertical, 12)
                                        .background {
                                            if appTag == t.0 {
                                                RoundedRectangle(cornerRadius: 15, style: .continuous).fill(T.gradH)
                                                    .matchedGeometryEffect(id: "tag", in: tagNS)
                                                    .shadow(color: T.neon.opacity(0.5), radius: 10, y: 4)
                                            } else {
                                                RoundedRectangle(cornerRadius: 15, style: .continuous)
                                                    .fill(Color.white.opacity(0.05))
                                                    .overlay(RoundedRectangle(cornerRadius: 15, style: .continuous)
                                                        .stroke(Color.white.opacity(0.10), lineWidth: 1))
                                            }
                                        }
                                }.buttonStyle(PressStyle())
                            }
                        }
                    }
                    HStack(spacing: 12) {
                        Image(systemName: "banknote.fill").foregroundColor(T.cyan)
                        Text("Price").font(.subheadline.weight(.semibold)).foregroundColor(.white)
                        Spacer()
                        TextField("1500", text: $price).keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing).foregroundColor(.white)
                            .font(.headline).frame(width: 110)
                            .padding(.horizontal, 12).padding(.vertical, 10).glass(14)
                    }
                    HStack(spacing: 12) {
                        Image(systemName: "person.fill").foregroundColor(T.cyan)
                        TextField("Customer name (note)…", text: $note).foregroundColor(.white)
                    }
                    .padding(.horizontal, 14).padding(.vertical, 14).glass(16)
                }.padding(18).glass(28).entrance(2)

                Button {
                    guard !creating else { return }
                    creating = true; haptic(.medium)
                    Task {
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.85)) {
                            created = []
                        }
                        let made = await store.create(count: count, days: preset == 0 ? nil : preset,
                            devices: devices, price: Double(price) ?? 1500, appTag: appTag, note: note)
                        withAnimation(.spring(response: 0.55, dampingFraction: 0.82)) { created = made }
                        creating = false
                    }
                } label: {
                    HStack(spacing: 10) {
                        if creating { ProgressView().tint(.white) }
                        else { Image(systemName: "bolt.fill").font(.headline) }
                        Text(creating ? "Creating…" : "Create \(count) key\(count == 1 ? "" : "s")")
                            .font(.headline.weight(.heavy))
                    }
                    .foregroundColor(.white).frame(maxWidth: .infinity).padding(.vertical, 18)
                    .background(T.gradH, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(Color.white.opacity(0.35), lineWidth: 1))
                    .shadow(color: T.neon.opacity(0.6), radius: 20, y: 9)
                }.buttonStyle(PressStyle()).entrance(3)

                if !created.isEmpty {
                    HStack {
                        Label("Your new keys", systemImage: "sparkles").font(.headline).foregroundColor(.white)
                        Spacer()
                        if created.count > 1 {
                            Button("Copy all") { store.copy(created.joined(separator: "\n")) }
                                .font(.subheadline.bold()).foregroundColor(T.cyan)
                        }
                    }.entrance(4)
                    ForEach(Array(created.enumerated()), id: \.element) { i, k in
                        HStack(spacing: 12) {
                            Image(systemName: "key.fill").foregroundColor(T.cyan)
                            Text(k).font(.system(size: 13, weight: .bold, design: .monospaced))
                                .foregroundColor(.white).lineLimit(1).minimumScaleFactor(0.7)
                            Spacer()
                            Button { store.copy(k) } label: {
                                Image(systemName: "doc.on.doc.fill").foregroundColor(T.cyan)
                                    .frame(width: 36, height: 36)
                                    .background(T.neon.opacity(0.13), in: Circle())
                            }.buttonStyle(PressStyle())
                            Button { store.copy(store.custMsg(k)) } label: {
                                Image(systemName: "message.fill").foregroundColor(T.cyan)
                                    .frame(width: 36, height: 36)
                                    .background(T.neon.opacity(0.13), in: Circle())
                            }.buttonStyle(PressStyle())
                        }
                        .padding(14).glass(20, glow: true).entrance(i + 4)
                        .transition(.scale(scale: 0.92).combined(with: .opacity))
                    }
                }
            }
            .padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 118)
        }
    }
}

// MARK: - Log
func logStyle(_ type: String?) -> (String, Color) {
    let t = (type ?? "").lowercased()
    if t.contains("creat") { return ("plus.circle.fill", T.cyan) }
    if t.contains("activ") { return ("checkmark.circle.fill", Color(red: 0.25, green: 0.95, blue: 0.55)) }
    if t.contains("revok") || t.contains("delet") { return ("xmark.octagon.fill", Color(red: 1.0, green: 0.40, blue: 0.45)) }
    if t.contains("fail") || t.contains("error") { return ("exclamationmark.triangle.fill", Color(red: 1.0, green: 0.65, blue: 0.20)) }
    if t.contains("log"+"in") { return ("person.crop.circle.fill", T.neon) }
    if t.contains("extend") || t.contains("edit") || t.contains("update") { return ("pencil.circle.fill", T.cyan) }
    return ("bolt.circle.fill", T.neon)
}

struct LogView: View {
    @EnvironmentObject var store: Store
    @State private var loaded = false
    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Activity").font(.system(size: 34, weight: .heavy, design: .rounded)).foregroundColor(.white)
                    Text("Everything happening in your panel").font(.subheadline).foregroundColor(T.sub)
                }.entrance(0)

                if !loaded && store.events.isEmpty {
                    VStack(spacing: 12) { ShimmerCard(); ShimmerCard(); ShimmerCard() }
                } else if store.events.isEmpty {
                    EmptyState(icon: "bolt.slash.fill", title: "No activity yet",
                               subtitle: "Key creations and activations will appear here")
                        .entrance(1)
                } else {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(store.events.enumerated()), id: \.element.id) { i, e in
                            let style = logStyle(e.type)
                            HStack(alignment: .top, spacing: 14) {
                                VStack(spacing: 0) {
                                    ZStack {
                                        Circle().fill(style.1.opacity(0.16)).frame(width: 42, height: 42)
                                        Circle().stroke(style.1.opacity(0.45), lineWidth: 1).frame(width: 42, height: 42)
                                        Image(systemName: style.0).font(.system(size: 18, weight: .bold))
                                            .foregroundColor(style.1)
                                    }
                                    if i < store.events.count - 1 {
                                        Rectangle().fill(LinearGradient(
                                            colors: [style.1.opacity(0.45), T.neon.opacity(0.08)],
                                            startPoint: .top, endPoint: .bottom))
                                            .frame(width: 2).frame(minHeight: 26)
                                    }
                                }
                                VStack(alignment: .leading, spacing: 3) {
                                    Text((e.type ?? "event").capitalized)
                                        .font(.subheadline.weight(.bold)).foregroundColor(.white)
                                    if let d = e.detail, !d.isEmpty {
                                        Text(d).font(.caption).foregroundColor(T.sub)
                                    }
                                    Text(fmtDate(e.t)).font(.caption2).foregroundColor(T.faint)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(14).glass(20)
                                .padding(.bottom, 12)
                            }
                            .entrance(i + 1)
                        }
                    }
                }
            }
            .padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 118)
        }
        .refreshable { await store.loadLog() }
        .task { await store.loadLog(); loaded = true }
    }
}

// MARK: - Floating Liquid Glass navigation
enum Tab: String, CaseIterable {
    case dashboard, keys, create, log
    var title: String { rawValue.capitalized }
    var icon: String {
        switch self {
        case .dashboard: return "chart.bar.fill"
        case .keys: return "key.fill"
        case .create: return "plus.circle.fill"
        case .log: return "bolt.fill"
        }
    }
}

struct FloatingNav: View {
    @Binding var tab: Tab
    @Namespace private var ns
    var body: some View {
        HStack(spacing: 4) {
            ForEach(Tab.allCases, id: \.self) { t in
                Button {
                    haptic()
                    withAnimation(.spring(response: 0.45, dampingFraction: 0.75)) { tab = t }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: t.icon)
                            .font(.system(size: 20, weight: .bold))
                            .scaleEffect(tab == t ? 1.12 : 1)
                        Text(t.title).font(.caption2.weight(.heavy))
                    }
                    .foregroundColor(tab == t ? .white : T.sub)
                    .frame(maxWidth: .infinity).padding(.vertical, 11)
                    .background {
                        if tab == t {
                            RoundedRectangle(cornerRadius: 24, style: .continuous).fill(T.gradH)
                                .matchedGeometryEffect(id: "navPill", in: ns)
                                .shadow(color: T.neon.opacity(0.65), radius: 16, y: 6)
                        }
                    }
                }.buttonStyle(PressStyle())
            }
        }
        .padding(6)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 30, style: .continuous))
        .background(RoundedRectangle(cornerRadius: 30, style: .continuous)
            .fill(LinearGradient(colors: [Color.white.opacity(0.10), T.neon.opacity(0.06)],
                                 startPoint: .top, endPoint: .bottom)))
        .overlay(RoundedRectangle(cornerRadius: 30, style: .continuous).stroke(T.border, lineWidth: 1))
        .shadow(color: Color.black.opacity(0.55), radius: 24, y: 12)
        .shadow(color: T.neon.opacity(0.25), radius: 18, y: 6)
        .padding(.horizontal, 18)
    }
}

struct RootView: View {
    @EnvironmentObject var store: Store
    @State private var tab: Tab = .dashboard
    var body: some View {
        ZStack(alignment: .bottom) {
            BackgroundView()
            Group {
                switch tab {
                case .dashboard: DashboardView()
                case .keys: KeysView()
                case .create: CreateView()
                case .log: LogView()
                }
            }
            .transition(.asymmetric(
                insertion: .opacity.combined(with: .scale(scale: 0.985)).combined(with: .move(edge: .bottom)),
                removal: .opacity))
            .animation(.spring(response: 0.5, dampingFraction: 0.85), value: tab)

            VStack(spacing: 12) {
                if !store.toast.isEmpty {
                    HStack(spacing: 9) {
                        Image(systemName: "checkmark.circle.fill").foregroundColor(T.cyan)
                        Text(store.toast).font(.subheadline.weight(.bold)).foregroundColor(.white)
                    }
                    .padding(.horizontal, 18).padding(.vertical, 13).glass(20, glow: true)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                FloatingNav(tab: $tab)
            }
            .padding(.bottom, 10)
            .animation(.spring(response: 0.45, dampingFraction: 0.8), value: store.toast)
        }
        .preferredColorScheme(.dark)
        .task { await store.load() }
    }
}

@main struct HamzaKeysApp: App {
    @StateObject var store = Store()
    var body: some Scene {
        WindowGroup {
            RootView().environmentObject(store)
        }
    }
}
