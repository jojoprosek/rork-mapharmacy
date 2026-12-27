import SwiftUI
import CoreLocation
import Observation

nonisolated enum AppTab: Hashable { case home, map, messages, orders, profile }

@Observable
final class AppModel {
    var tab: AppTab = .home
    var showLogin = false
    var errorMessage: String?

    // Session
    private(set) var isSignedIn = false
    private(set) var phone = ""

    // Catalogue (gardé sur le téléphone pour les connexions faibles)
    private(set) var catalog = AppModel.cachedCatalog()
    private(set) var isLoading = false
    private(set) var isOffline = false

    // Recherche
    var selectedMedicine: Medicine?

    // Compte
    private(set) var orders: [Order] = []
    private(set) var messages: [ChatMessage] = []
    private(set) var favoriteIDs: [String] = UserDefaults.standard.stringArray(forKey: "favorites") ?? []

    // Démonstration du suivi
    var demoOrder: Order?

    @ObservationIgnored private let backend = Backend()

    var pharmacies: [Pharmacy] { catalog.pharmacies }
    var medicines: [Medicine] { catalog.medicines }
    var tips: [HealthTip] { catalog.tips }
    var favorites: [Pharmacy] { pharmacies.filter { favoriteIDs.contains($0.id) } }

    func start() async {
        syncSession()
        await loadCatalog()
        await loadAccount()
    }

    // MARK: Catalogue

    private static var cacheURL: URL { URL.cachesDirectory.appending(path: "catalog.json") }

    private static func cachedCatalog() -> Catalog {
        guard let data = try? Data(contentsOf: cacheURL), let value = try? JSONDecoder().decode(Catalog.self, from: data) else { return Catalog() }
        return value
    }

    func loadCatalog() async {
        isLoading = true
        defer { isLoading = false }
        do {
            var fresh = Catalog()
            fresh.pharmacies = try await backend.get("pharmacies?select=*&order=name")
            fresh.medicines = try await backend.get("medicines?select=*&order=id")
            fresh.offers = try await backend.get("offers?select=*&limit=5000")
            fresh.tips = try await backend.get("tips?select=*&order=id")
            catalog = fresh
            isOffline = false
            if let data = try? JSONEncoder().encode(fresh) { try? data.write(to: Self.cacheURL, options: .atomic) }
        } catch {
            isOffline = true
        }
    }

    func search(_ query: String) -> [Medicine] {
        let options: String.CompareOptions = [.diacriticInsensitive, .caseInsensitive]
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return [] }
        return medicines.filter { $0.name.range(of: q, options: options) != nil }
    }

    func medicine(_ id: String) -> Medicine? { medicines.first { $0.id == id } }
    func pharmacy(_ id: String) -> Pharmacy? { pharmacies.first { $0.id == id } }

    /// Disponibles d'abord, puis du plus proche au plus éloigné.
    func offers(for medicine: Medicine, from coordinate: CLLocationCoordinate2D) -> [Offer] {
        catalog.offers
            .filter { $0.medicineId == medicine.id }
            .compactMap { record in
                pharmacy(record.pharmacyId).map {
                    Offer(pharmacy: $0, medicine: medicine, price: record.price,
                          availability: record.available ? .available : .unavailable, updatedAt: record.updatedAt)
                }
            }
            .sorted {
                if $0.isAvailable != $1.isAvailable { return $0.isAvailable }
                return $0.pharmacy.distance(from: coordinate) < $1.pharmacy.distance(from: coordinate)
            }
    }

    func showOnMap(_ medicine: Medicine) {
        selectedMedicine = medicine
        tab = .map
    }

    // MARK: Favoris (sur le téléphone)

    func isFavorite(_ pharmacy: Pharmacy) -> Bool { favoriteIDs.contains(pharmacy.id) }

    func toggleFavorite(_ pharmacy: Pharmacy) {
        if let index = favoriteIDs.firstIndex(of: pharmacy.id) { favoriteIDs.remove(at: index) } else { favoriteIDs.append(pharmacy.id) }
        UserDefaults.standard.set(favoriteIDs, forKey: "favorites")
    }

    // MARK: Compte

    private func syncSession() {
        isSignedIn = backend.session != nil
        phone = backend.session?.user.phone ?? ""
        if !isSignedIn { orders = []; messages = [] }
    }

    func sendCode(phone: String) async throws { try await backend.sendCode(phone: phone) }

    func verify(phone: String, code: String) async throws {
        try await backend.verify(phone: phone, code: code)
        syncSession()
        await loadAccount()
    }

    func signOut() async {
        await backend.signOut()
        syncSession()
    }

    func deleteAccount() async {
        do { try await backend.deleteAccount() } catch { errorMessage = error.localizedDescription }
        syncSession()
    }

    func loadAccount() async {
        guard isSignedIn else { return }
        do {
            orders = try await backend.get("orders?select=*&order=created_at.desc")
            messages = try await backend.get("messages?select=*&order=created_at")
        } catch {
            if backend.session == nil { syncSession() }
        }
    }

    func placeOrder(offer: Offer, payment: PaymentMethod, destination: CLLocationCoordinate2D, note: String, prescription: Data?) async throws -> Order {
        defer { syncSession() }
        var values: [String: Any] = ["pharmacy_id": offer.pharmacy.id, "medicine_id": offer.medicine.id, "payment": payment.rawValue,
                                     "latitude": destination.latitude, "longitude": destination.longitude, "note": String(note.prefix(500))]
        if let prescription { values["prescription_path"] = try await backend.uploadPrescription(prescription) }
        let order: Order = try await backend.insert("orders", values)
        orders.insert(order, at: 0)
        return order
    }

    // MARK: Messages

    func conversation(with pharmacyID: String) -> [ChatMessage] { messages.filter { $0.pharmacyId == pharmacyID } }

    func send(_ text: String, to pharmacy: Pharmacy) async throws {
        defer { syncSession() }
        let message: ChatMessage = try await backend.insert("messages", ["pharmacy_id": pharmacy.id, "text": String(text.prefix(1000))])
        messages.append(message)
    }

    func sendPrescription(_ jpeg: Data, to pharmacy: Pharmacy, delivery: Bool, note: String) async throws {
        defer { syncSession() }
        let path = try await backend.uploadPrescription(jpeg)
        let extra = note.isEmpty ? "" : " Note : \(note)"
        let text = "Ordonnance envoyée · \(delivery ? "Livraison" : "Retrait sur place").\(extra)"
        let message: ChatMessage = try await backend.insert("messages", [
            "pharmacy_id": pharmacy.id, "text": String(text.prefix(1000)), "kind": "prescription", "prescription_path": path
        ])
        messages.append(message)
    }
}
