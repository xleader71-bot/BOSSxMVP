import SwiftUI
import UIKit

let API = "https://bossxmvp-keys.bossxmvp.workers.dev"
let neon = Color(red: 0.10, green: 0.61, blue: 1.0)
let bg = Color(red: 0.01, green: 0.02, blue: 0.06)
let card = Color(red: 0.05, green: 0.09, blue: 0.18)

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

@MainActor final class Store: ObservableObject {
    // App token split into parts; NO login screen (Hadi-only app, never share IPA)
    let token: String = ["bkapp_6f40df", "373bd3df3134", "e4aab934c46d", "93eca58d76a3", "46b2e8"].joined()
    @Published var keys: [KeyRec] = []
    @Published var stats: Stats? = nil
    @Published var settings: Settings? = nil
    @Published var events: [LogEvent] = []
    @Published var errorText = ""
    @Published var toast = ""
    @Published var loading = false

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
    }
    func loadLog() async {
        if let d = try? await req("/api/admin/log"), let r = try? JSONDecoder().decode(LogResp.self, from: d) {
            events = r.events ?? []
        }
    }
    func act(_ path: String, _ body: [String: Any], _ msg: String) async {
        do {
            let d = try await req(path, method: "POST", body: body)
            let r = try JSONDecoder().decode(OkResp.self, from: d)
            toast = r.ok ? msg : (r.error ?? "Error")
        } catch { toast = "No connection" }
        await load()
    }
    func create(count: Int, days: Int?, devices: Int, price: Double, appTag: String, note: String) async -> [String] {
        var body: [String: Any] = ["count": count, "maxDevices": devices, "price": price, "appTag": appTag, "note": note]
        if let days { body["durationDays"] = days } else { body["durationDays"] = NSNull() }
        do {
            let d = try await req("/api/admin/create", method: "POST", body: body)
            let r = try JSONDecoder().decode(CreateResp.self, from: d)
            toast = r.ok ? "Keys created ✅" : (r.error ?? "Error")
            await load()
            return r.keys ?? []
        } catch { toast = "No connection"; return [] }
    }
    func custMsg(_ k: String) -> String {
        (settings?.template ?? "Your BOSSxMVP key: {key}").replacingOccurrences(of: "{key}", with: k)
    }
}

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
    switch s { case "active": return .green; case "unused": return neon; case "expired": return .orange; case "revoked": return .red; default: return .gray }
}

struct StatCard: View {
    var value: String; var label: String
    var body: some View {
        VStack(spacing: 2) {
            Text(value).font(.title2.bold()).foregroundColor(neon)
            Text(label).font(.caption).foregroundColor(.gray)
        }.frame(maxWidth: .infinity).padding(.vertical, 12)
        .background(card).cornerRadius(14)
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(neon.opacity(0.35)))
    }
}

struct Header: View {
    var body: some View {
        VStack(spacing: 6) {
            Text("👑").font(.system(size: 40))
            Text("BOSS").font(.largeTitle.bold().italic()).foregroundColor(.white)
                + Text("xMVP").font(.largeTitle.bold().italic()).foregroundColor(neon)
            Text("KEY PANEL").font(.caption.bold()).foregroundColor(neon).tracking(4)
            if let img = UIImage(named: "BossBanner") {
                Image(uiImage: img).resizable().scaledToFill().frame(height: 110).clipped().cornerRadius(14)
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(neon.opacity(0.5)))
            }
        }
    }
}

struct DashboardView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                Header()
                if !store.errorText.isEmpty { Text(store.errorText).foregroundColor(.red) }
                if let s = store.stats {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        StatCard(value: "\(s.total ?? 0)", label: "Total keys")
                        StatCard(value: "\(s.active ?? 0)", label: "Active")
                        StatCard(value: "\(s.unused ?? 0)", label: "Unused")
                        StatCard(value: "\(s.expired ?? 0)", label: "Expired")
                        StatCard(value: "\(s.revoked ?? 0)", label: "Revoked")
                        StatCard(value: "\(s.expiring7 ?? 0)", label: "Expiring 7d")
                        StatCard(value: "\(s.devices ?? 0)", label: "Devices")
                        StatCard(value: "\(s.lifetime ?? 0)", label: "Lifetime")
                        StatCard(value: "\(s.createdToday ?? 0)", label: "Created today")
                        StatCard(value: "\(s.activatedToday ?? 0)", label: "Activated today")
                    }
                    StatCard(value: NumberFormatter.localizedString(from: NSNumber(value: s.revenue ?? 0), number: .decimal), label: "Est. revenue")
                } else if store.loading { ProgressView().tint(neon) }
                Button("↻ Refresh") { Task { await store.load() } }
                    .foregroundColor(.white).padding().frame(maxWidth: .infinity)
                    .background(neon).cornerRadius(12)
            }.padding()
        }.background(bg.ignoresSafeArea())
        .refreshable { await store.load() }
    }
}

struct KeyDetail: View {
    @EnvironmentObject var store: Store
    var k: KeyRec
    @State private var note = ""
    @State private var confirmDelete = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(k.key).font(.headline.monospaced()).foregroundColor(neon).textSelection(.enabled)
                Text("\((k.status ?? "").capitalized) · \(daysLeft(k))").foregroundColor(statusColor(k.status)).bold()
                Group {
                    Text("Note: \(k.note ?? "—")")
                    Text("App: \(k.appTag ?? "both") · Price: \(Int(k.price ?? 0))")
                    Text("Devices: \(k.devices?.count ?? 0)/\(k.maxDevices ?? 1)")
                    Text("Created: \(fmtDate(k.created))")
                    Text("Expires: \(k.expiresAt != nil ? fmtDate(k.expiresAt) : daysLeft(k))")
                    if let devs = k.devices, !devs.isEmpty {
                        ForEach(devs, id: \.ident) { d in Text("📱 \(d.name ?? "device") · \(fmtDate(d.lastSeen ?? d.firstSeen))").font(.caption) }
                    }
                }.foregroundColor(.white)
                HStack {
                    Button("Copy key") { UIPasteboard.general.string = k.key; store.toast = "Copied ✅" }
                    Button("Copy customer msg") { UIPasteboard.general.string = store.custMsg(k.key); store.toast = "Copied ✅" }
                }.buttonStyle(.bordered).tint(neon)
                HStack {
                    Button("+1d") { Task { await store.act("/api/admin/extend", ["key": k.key, "days": 1], "Extended ✅") } }
                    Button("+7d") { Task { await store.act("/api/admin/extend", ["key": k.key, "days": 7], "Extended ✅") } }
                    Button("+30d") { Task { await store.act("/api/admin/extend", ["key": k.key, "days": 30], "Extended ✅") } }
                }.buttonStyle(.bordered).tint(neon)
                HStack {
                    Button(k.revoked == true ? "Restore" : "Revoke") {
                        Task { await store.act("/api/admin/revoke", ["key": k.key], "Done ✅") }
                    }
                    Button("Reset devices") { Task { await store.act("/api/admin/reset-devices", ["key": k.key], "Devices reset ✅") } }
                }.buttonStyle(.bordered).tint(.orange)
                TextField("Edit note", text: $note).textFieldStyle(.roundedBorder)
                Button("Save note") { Task { await store.act("/api/admin/update", ["key": k.key, "note": note], "Saved ✅") } }
                    .buttonStyle(.bordered).tint(neon)
                Button("Delete key", role: .destructive) { confirmDelete = true }
                    .buttonStyle(.bordered).tint(.red)
                    .confirmationDialog("Delete this key forever?", isPresented: $confirmDelete) {
                        Button("Delete", role: .destructive) { Task { await store.act("/api/admin/delete", ["key": k.key], "Deleted ✅") } }
                    }
                if !store.toast.isEmpty { Text(store.toast).foregroundColor(neon) }
            }.padding()
        }.background(bg.ignoresSafeArea())
        .navigationTitle("Key").onAppear { note = k.note ?? "" }
    }
}

struct KeysView: View {
    @EnvironmentObject var store: Store
    @State private var search = ""
    @State private var filter = "all"
    var filtered: [KeyRec] {
        store.keys.filter { k in
            (filter == "all" || k.status == filter) &&
            (search.isEmpty || k.key.lowercased().contains(search.lowercased()) || (k.note ?? "").lowercased().contains(search.lowercased()))
        }
    }
    var body: some View {
        NavigationStack {
            VStack {
                Picker("Filter", selection: $filter) {
                    Text("All").tag("all"); Text("Active").tag("active"); Text("Unused").tag("unused")
                    Text("Expired").tag("expired"); Text("Revoked").tag("revoked")
                }.pickerStyle(.segmented).padding(.horizontal)
                List(filtered) { k in
                    NavigationLink(destination: KeyDetail(k: k)) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(k.key).font(.subheadline.monospaced().bold()).foregroundColor(.white)
                            Text("\((k.note ?? "").isEmpty ? "—" : k.note!) · \(daysLeft(k)) · \(k.devices?.count ?? 0)/\(k.maxDevices ?? 1) 📱")
                                .font(.caption).foregroundColor(.gray)
                        }
                    }.listRowBackground(card)
                }.listStyle(.plain).scrollContentBackground(.hidden)
            }.background(bg.ignoresSafeArea())
            .navigationTitle("Keys (\(filtered.count))")
            .searchable(text: $search, prompt: "Search key or note")
            .refreshable { await store.load() }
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
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Create keys").font(.title.bold()).foregroundColor(.white)
                Stepper("Count: \(count)", value: $count, in: 1...100).foregroundColor(.white)
                Text("Duration").foregroundColor(.gray)
                Picker("Duration", selection: $preset) {
                    Text("1d").tag(1); Text("7d").tag(7); Text("30d").tag(30); Text("90d").tag(90); Text("Lifetime").tag(0)
                }.pickerStyle(.segmented)
                Stepper("Devices: \(devices)", value: $devices, in: 1...10).foregroundColor(.white)
                TextField("Price", text: $price).keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                Picker("App", selection: $appTag) {
                    Text("App").tag("app"); Text("Signer").tag("signer"); Text("Both").tag("both")
                }.pickerStyle(.segmented)
                TextField("Note (customer name)", text: $note).textFieldStyle(.roundedBorder)
                Button("👑 Create \(count) key(s)") {
                    Task {
                        created = await store.create(count: count, days: preset == 0 ? nil : preset,
                            devices: devices, price: Double(price) ?? 1500, appTag: appTag, note: note)
                    }
                }.foregroundColor(.white).bold().padding().frame(maxWidth: .infinity)
                .background(neon).cornerRadius(12)
                ForEach(created, id: \.self) { k in
                    HStack {
                        Text(k).font(.caption.monospaced()).foregroundColor(neon)
                        Spacer()
                        Button("Copy") { UIPasteboard.general.string = k; store.toast = "Copied ✅" }
                        Button("Msg") { UIPasteboard.general.string = store.custMsg(k); store.toast = "Copied ✅" }
                    }.padding(8).background(card).cornerRadius(10)
                }
                if created.count > 1 {
                    Button("Copy all keys") { UIPasteboard.general.string = created.joined(separator: "\n"); store.toast = "Copied ✅" }
                        .buttonStyle(.bordered).tint(neon)
                }
                if !store.toast.isEmpty { Text(store.toast).foregroundColor(neon) }
            }.padding()
        }.background(bg.ignoresSafeArea())
    }
}

struct LogView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        List(store.events) { e in
            VStack(alignment: .leading) {
                Text("\(e.type ?? "") · \(e.detail ?? "")").foregroundColor(.white).font(.subheadline)
                Text(fmtDate(e.t)).font(.caption).foregroundColor(.gray)
            }.listRowBackground(card)
        }.listStyle(.plain).scrollContentBackground(.hidden)
        .background(bg.ignoresSafeArea())
        .navigationTitle("Activity")
        .refreshable { await store.loadLog() }
        .task { await store.loadLog() }
    }
}

@main struct BossKeysApp: App {
    @StateObject var store = Store()
    var body: some Scene {
        WindowGroup {
            TabView {
                DashboardView().tabItem { Label("Dashboard", systemImage: "chart.bar.fill") }
                KeysView().tabItem { Label("Keys", systemImage: "key.fill") }
                CreateView().tabItem { Label("Create", systemImage: "plus.circle.fill") }
                NavigationStack { LogView() }.tabItem { Label("Log", systemImage: "list.bullet") }
            }.tint(neon).preferredColorScheme(.dark)
            .environmentObject(store)
            .task { await store.load() }
        }
    }
}
