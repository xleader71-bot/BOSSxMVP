import SwiftUI
import AudioToolbox
import UserNotifications

let API = "https://pak-elda.bossxmvp.workers.dev"

struct Item: Codable, Identifiable {
    var name: String; var qty: Int
    var drinks: [String]?; var meats: [String]?
    var unitPriceCents: Int?; var lineTotalCents: Int?
    var id: String { name + String(qty) + (drinks?.joined() ?? "") + (meats?.joined() ?? "") }
}
struct Order: Codable, Identifiable {
    var id: String; var key: String; var ts: Double; var when: String?
    var status: String; var items: [Item]; var extras: [String]?; var salsa: String?
    var entrega: String?; var name: String?; var phone: String?; var address: String?; var notes: String?
    var totalCents: Int?; var totalFormatted: String?
    var paymentMethod: String?; var paymentState: String?; var payment: String?
}
struct LoginResp: Codable { var ok: Bool; var token: String?; var error: String? }
struct OrdersResp: Codable { var ok: Bool; var orders: [Order]?; var error: String? }
struct OkResp: Codable { var ok: Bool; var error: String? }

@MainActor final class Store: ObservableObject {
    @Published var token: String = UserDefaults.standard.string(forKey: "pe_token") ?? ""
    @Published var orders: [Order] = []
    @Published var errorText = ""
    @Published var loading = false
    private var knownIDs: Set<String> = []
    private var firstLoad = true

    func login(password: String) async {
        loading = true; defer { loading = false }
        do {
            var req = URLRequest(url: URL(string: API + "/api/admin/login")!)
            req.httpMethod = "POST"
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONSerialization.data(withJSONObject: ["password": password])
            let (data, _) = try await URLSession.shared.data(for: req)
            let r = try JSONDecoder().decode(LoginResp.self, from: data)
            if let t = r.token, r.ok {
                token = t; UserDefaults.standard.set(t, forKey: "pe_token"); errorText = ""
                firstLoad = true; await load()
            } else { errorText = r.error ?? "Contraseña incorrecta" }
        } catch { errorText = "Sin conexión. Inténtalo otra vez." }
    }
    func logout() {
        token = ""; orders = []; knownIDs = []
        UserDefaults.standard.removeObject(forKey: "pe_token")
        UIApplication.shared.applicationIconBadgeNumber = 0
    }
    private func authed(_ path: String, method: String = "GET", body: [String: String]? = nil) async throws -> Data {
        var req = URLRequest(url: URL(string: API + path)!)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer " + token, forHTTPHeaderField: "Authorization")
        if let body { req.httpBody = try JSONSerialization.data(withJSONObject: body) }
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let http = resp as? HTTPURLResponse, http.statusCode == 401 { logout() }
        return data
    }
    func load() async {
        guard !token.isEmpty else { return }
        do {
            let data = try await authed("/api/admin/orders")
            let r = try JSONDecoder().decode(OrdersResp.self, from: data)
            guard let list = r.orders else { return }
            let ids = Set(list.map { $0.id })
            if !firstLoad {
                let fresh = list.filter { !knownIDs.contains($0.id) && $0.status == "nuevo" }
                if !fresh.isEmpty {
                    AudioServicesPlaySystemSound(1007)
                    AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
                }
            }
            firstLoad = false; knownIDs = ids; orders = list
            UIApplication.shared.applicationIconBadgeNumber = list.filter { $0.status == "nuevo" }.count
        } catch { /* keep last list */ }
    }
    func action(_ path: String, _ body: [String: String]) async {
        _ = try? await authed(path, method: "POST", body: body)
        await load()
    }
}

let bg = Color(red: 0.09, green: 0.06, blue: 0.03)
let card = Color(red: 0.16, green: 0.11, blue: 0.06)
let accent = Color(red: 1.0, green: 0.62, blue: 0.15)
let cream = Color(red: 1.0, green: 0.97, blue: 0.92)

func statusLabel(_ o: Order) -> String {
    switch o.status {
    case "nuevo": return "🆕 Nuevo"
    case "preparacion": return "👨‍🍳 En preparación"
    case "entregado": return "✅ Entregado"
    default: return o.status
    }
}
func payLabel(_ o: Order) -> String {
    switch o.paymentState {
    case "esperando": return "⏳ Esperando pago"
    case "pagado": return "💳 Pagado ✅"
    case "fallido": return "❌ Pago fallido"
    default: return "💵 Pagar al recoger / entregar"
    }
}

struct LoginView: View {
    @EnvironmentObject var store: Store
    @State private var password = ""
    var body: some View {
        ZStack {
            bg.ignoresSafeArea()
            VStack(spacing: 18) {
                Text("👑🥙").font(.system(size: 64))
                Text("Pak Elda").font(.largeTitle.bold()).foregroundColor(cream)
                Text("Pedidos · Admin").foregroundColor(.orange)
                SecureField("Contraseña de admin", text: $password)
                    .textContentType(.password)
                    .padding().background(card).cornerRadius(14).foregroundColor(cream)
                if !store.errorText.isEmpty {
                    Text(store.errorText).foregroundColor(.red).font(.footnote).multilineTextAlignment(.center)
                }
                Button {
                    Task { await store.login(password: password) }
                } label: {
                    Text(store.loading ? "Entrando…" : "Entrar")
                        .font(.headline).frame(maxWidth: .infinity).padding()
                        .background(accent).foregroundColor(.black).cornerRadius(14)
                }.disabled(password.isEmpty || store.loading)
                Text("La misma contraseña de tu página admin.").font(.caption).foregroundColor(.gray)
            }.padding(28)
        }
    }
}

struct OrderRow: View {
    var o: Order
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(o.id).font(.headline).foregroundColor(cream)
                Spacer()
                Text(o.totalFormatted ?? "").font(.headline).foregroundColor(accent)
            }
            Text(statusLabel(o) + "  ·  " + payLabel(o)).font(.subheadline).foregroundColor(.orange)
            Text(o.items.map { "\($0.qty)× \($0.name)" }.joined(separator: ", "))
                .font(.subheadline).foregroundColor(cream).lineLimit(2)
            HStack {
                Text(o.name ?? "").foregroundColor(.gray)
                Spacer()
                Text(o.when ?? "").font(.caption).foregroundColor(.gray)
            }.font(.subheadline)
            Text(o.entrega == "domicilio" ? "🛵 A domicilio · Envío gratis" : "🏪 Recogida")
                .font(.caption).foregroundColor(.gray)
        }
        .padding().background(card).cornerRadius(16)
    }
}

struct DetailView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    var orderID: String
    @State private var confirmDelete = false
    @State private var confirmPaid = false
    var o: Order? { store.orders.first { $0.id == orderID } }
    var body: some View {
        ZStack {
            bg.ignoresSafeArea()
            if let o {
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack {
                            Text(o.id).font(.title2.bold()).foregroundColor(cream)
                            Spacer()
                            Text(o.totalFormatted ?? "").font(.title2.bold()).foregroundColor(accent)
                        }
                        Text(statusLabel(o) + "  ·  " + payLabel(o)).foregroundColor(.orange)
                        if let p = o.payment { Text(p).font(.footnote).foregroundColor(.gray) }
                        Divider().background(Color.gray)
                        ForEach(o.items) { it in
                            VStack(alignment: .leading, spacing: 3) {
                                Text("\(it.qty)× \(it.name)").font(.headline).foregroundColor(cream)
                                if let meats = it.meats, !meats.isEmpty {
                                    Text("🍖 Carne: " + meats.joined(separator: ", ")).foregroundColor(.orange)
                                }
                                if let drinks = it.drinks, !drinks.isEmpty {
                                    Text("🥤 " + drinks.joined(separator: ", ")).foregroundColor(cream)
                                }
                            }.font(.subheadline)
                        }
                        if let ex = o.extras, !ex.isEmpty {
                            Text("🥬 " + ex.joined(separator: ", ")).foregroundColor(cream)
                        }
                        if let s = o.salsa { Text("🌶️ " + s).foregroundColor(cream) }
                        Divider().background(Color.gray)
                        Text("👤 " + (o.name ?? "")).foregroundColor(cream)
                        Text(o.entrega == "domicilio" ? "🛵 A domicilio · Envío gratis" : "🏪 Recogida").foregroundColor(cream)
                        if let a = o.address, !a.isEmpty { Text("📍 " + a).foregroundColor(cream) }
                        if let n = o.notes, !n.isEmpty { Text("📝 " + n).foregroundColor(.yellow) }
                        if let phone = o.phone, !phone.isEmpty {
                            Link(destination: URL(string: "tel://" + phone.filter { $0.isNumber || $0 == "+" })!) {
                                Text("📞 Llamar " + phone).font(.headline).frame(maxWidth: .infinity).padding()
                                    .background(Color.green).foregroundColor(.black).cornerRadius(14)
                            }
                        }
                        if o.paymentState == "esperando" {
                            Button { confirmPaid = true } label: {
                                Text("💳 Marcar Pagado ✅").font(.headline).frame(maxWidth: .infinity).padding()
                                    .background(accent).foregroundColor(.black).cornerRadius(14)
                            }
                        }
                        if o.status == "nuevo" {
                            Button { Task { await store.action("/api/admin/status", ["key": o.key, "status": "preparacion"]) } } label: {
                                Text("👨‍🍳 Preparando").font(.headline).frame(maxWidth: .infinity).padding()
                                    .background(card).foregroundColor(cream).cornerRadius(14)
                            }
                        }
                        if o.status != "entregado" {
                            Button { Task { await store.action("/api/admin/status", ["key": o.key, "status": "entregado"]) } } label: {
                                Text("✅ Entregado").font(.headline).frame(maxWidth: .infinity).padding()
                                    .background(card).foregroundColor(cream).cornerRadius(14)
                            }
                        }
                        Button(role: .destructive) { confirmDelete = true } label: {
                            Text("🗑️ Borrar pedido").frame(maxWidth: .infinity).padding()
                                .background(Color.red.opacity(0.2)).foregroundColor(.red).cornerRadius(14)
                        }
                    }.padding()
                }
                .confirmationDialog("¿Confirmas que está pagado en Revolut? Revisa importe y código PE- en la nota.",
                                    isPresented: $confirmPaid, titleVisibility: .visible) {
                    Button("Sí, pagado ✅") { Task { await store.action("/api/admin/mark-paid", ["key": o.key]) } }
                    Button("Cancelar", role: .cancel) {}
                }
                .confirmationDialog("¿Borrar este pedido?", isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button("Borrar", role: .destructive) {
                        Task { await store.action("/api/admin/delete", ["key": o.key]); dismiss() }
                    }
                    Button("Cancelar", role: .cancel) {}
                }
            } else {
                Text("Pedido no encontrado").foregroundColor(cream)
            }
        }
        .navigationTitle("Pedido").navigationBarTitleDisplayMode(.inline)
    }
}

struct OrdersView: View {
    @EnvironmentObject var store: Store
    @State private var filter = "todos"
    let filters: [(String, String)] = [
        ("todos", "Todos"), ("nuevo", "🆕 Nuevo"), ("esperando", "⏳ Esperando pago"),
        ("pagado", "💳 Pagados"), ("preparacion", "👨‍🍳 En preparación"), ("entregado", "✅ Entregados")
    ]
    var shown: [Order] {
        store.orders.filter { filter == "todos" || $0.status == filter || $0.paymentState == filter }
    }
    var body: some View {
        NavigationStack {
            ZStack {
                bg.ignoresSafeArea()
                VStack(spacing: 10) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(filters, id: \.0) { f in
                                Button(f.1) { filter = f.0 }
                                    .padding(.horizontal, 14).padding(.vertical, 8)
                                    .background(filter == f.0 ? accent : card)
                                    .foregroundColor(filter == f.0 ? .black : cream)
                                    .cornerRadius(20).font(.subheadline.bold())
                            }
                        }.padding(.horizontal)
                    }
                    if shown.isEmpty {
                        Spacer()
                        Text("🥙 Sin pedidos aquí").foregroundColor(.gray)
                        Spacer()
                    } else {
                        ScrollView {
                            LazyVStack(spacing: 12) {
                                ForEach(shown) { o in
                                    NavigationLink { DetailView(orderID: o.id) } label: { OrderRow(o: o) }
                                        .buttonStyle(.plain)
                                }
                            }.padding(.horizontal)
                        }
                        .refreshable { await store.load() }
                    }
                }
            }
            .navigationTitle("👑 Pak Elda Pedidos")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Salir") { store.logout() }.foregroundColor(accent)
                }
            }
        }
        .task {
            await store.load()
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 10_000_000_000)
                await store.load()
            }
        }
    }
}

@main struct PakEldaAdminApp: App {
    @StateObject var store = Store()
    init() {
        UNUserNotificationCenter.current().requestAuthorization(options: [.badge, .sound]) { _, _ in }
    }
    var body: some Scene {
        WindowGroup {
            Group {
                if store.token.isEmpty { LoginView() } else { OrdersView() }
            }
            .environmentObject(store)
            .preferredColorScheme(.dark)
        }
    }
}
