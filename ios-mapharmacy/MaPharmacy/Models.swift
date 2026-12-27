import Foundation
import CoreLocation

// MARK: - Modèles échangés avec l'API
// Règle importante : le client ne reçoit JAMAIS une quantité de stock, seulement une disponibilité.

nonisolated enum Availability: String, Codable, Hashable, Sendable {
    case available
    case unavailable
}

nonisolated struct Medicine: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let name: String
    let dosage: String
    let form: String
    let needsPrescription: Bool
    /// Médicaments, Parapharmacie, Médecine naturelle, Bébé et maternité
    let category: String

    var title: String { "\(name) \(dosage)" }
}

nonisolated struct Pharmacy: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let name: String
    let address: String
    let phone: String
    /// Position GPS exacte, saisie à l'inscription de la pharmacie (voir README).
    let latitude: Double
    let longitude: Double
    let opensAt: Int
    let closesAt: Int
    let offersDelivery: Bool
    /// Pharmacie de garde (fixé par l'API)
    let onDuty: Bool
    /// Fiche de démonstration : le numéro n'est pas joignable.
    let isExample: Bool

    var coordinate: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }

    func isOpen(at date: Date = .now) -> Bool {
        let hour = Calendar.current.component(.hour, from: date)
        return hour >= opensAt && hour < closesAt
    }

    func distance(from c: CLLocationCoordinate2D) -> Double {
        CLLocation(latitude: latitude, longitude: longitude).distance(from: CLLocation(latitude: c.latitude, longitude: c.longitude))
    }

    var isAlwaysOpen: Bool { opensAt == 0 && closesAt == 24 }

    var hoursText: String {
        if opensAt == 0 && closesAt == 24 { return "Ouvert 24 h / 24" }
        return String(format: "%02d h – %02d h", opensAt, closesAt)
    }
}

nonisolated struct OfferRecord: Codable, Sendable {
    let pharmacyId: String
    let medicineId: String
    let price: Int
    let available: Bool
    let updatedAt: Date
}

/// Un produit dans une pharmacie, tel que le voit le client.
nonisolated struct Offer: Identifiable, Hashable, Sendable {
    let pharmacy: Pharmacy
    let medicine: Medicine
    let price: Int
    let availability: Availability
    let updatedAt: Date

    var id: String { pharmacy.id + "-" + medicine.id }
    var isAvailable: Bool { availability == .available }
}

nonisolated enum PaymentMethod: String, Codable, CaseIterable, Identifiable, Sendable {
    case orangeMoney
    case mtnMomo
    case cash

    var id: String { rawValue }

    var title: String {
        switch self {
        case .orangeMoney: return "Orange Money"
        case .mtnMomo: return "MTN MoMo"
        case .cash: return "Espèces à la livraison"
        }
    }

    var icon: String {
        switch self {
        case .orangeMoney, .mtnMomo: return "iphone"
        case .cash: return "banknote.fill"
        }
    }
}

nonisolated enum OrderStatus: String, Codable, CaseIterable {
    case confirmed
    case preparing
    case onTheWay
    case delivered

    var title: String {
        switch self {
        case .confirmed: return "Commande confirmée"
        case .preparing: return "La pharmacie prépare votre colis"
        case .onTheWay: return "Votre livreur est en route"
        case .delivered: return "Livré"
        }
    }

    var step: Int {
        switch self {
        case .confirmed: return 0
        case .preparing: return 1
        case .onTheWay: return 2
        case .delivered: return 3
        }
    }
}

struct Courier: Hashable {
    let name: String
    let vehicle: String
}

nonisolated struct Order: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let pharmacyId: String
    let medicineId: String
    let price: Int
    let deliveryFee: Int
    let payment: PaymentMethod
    let latitude: Double
    let longitude: Double
    let deliveryCode: String
    let createdAt: Date

    var total: Int { price + deliveryFee }
    var destination: CLLocationCoordinate2D { CLLocationCoordinate2D(latitude: latitude, longitude: longitude) }
}

/// Position et statut du livreur (démonstration tant que l'outil livreur n'existe pas).
struct TrackingUpdate {
    let status: OrderStatus
    let courier: CLLocationCoordinate2D?
    let etaMinutes: Int
}

/// Estimation affichée avant de commander (le prix final vient de l'API).
struct DeliveryEstimate {
    let distance: Double

    var fee: Int {
        let raw = 4000 + (distance / 1000) * 1500
        return Int((raw / 500).rounded(.up)) * 500
    }

    var minutes: Int { 12 + Int((distance / 1000 * 3).rounded()) }
}

nonisolated enum Geo {
    /// Centre de Conakry, utilisé tant que la position du téléphone n'est pas connue.
    static let fallback = CLLocationCoordinate2D(latitude: 9.6412, longitude: -13.5784)
}


// MARK: - Catégories de produits

enum ProductCategory: String, CaseIterable, Identifiable {
    case medicaments = "Médicaments"
    case parapharmacie = "Parapharmacie"
    case naturelle = "Médecine naturelle"
    case bebe = "Bébé et maternité"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .medicaments: return "pills.fill"
        case .parapharmacie: return "drop.fill"
        case .naturelle: return "leaf.fill"
        case .bebe: return "heart.fill"
        }
    }
}

// MARK: - Messagerie avec le pharmacien

nonisolated enum MessageKind: String, Codable, Hashable, Sendable { case text, prescription }

nonisolated struct ChatMessage: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let pharmacyId: String
    let text: String
    let kind: MessageKind
    let fromPharmacy: Bool
    let createdAt: Date
}

nonisolated struct HealthTip: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let title: String
    let text: String
    let icon: String
}

nonisolated struct Catalog: Codable, Sendable {
    var pharmacies: [Pharmacy] = []
    var medicines: [Medicine] = []
    var offers: [OfferRecord] = []
    var tips: [HealthTip] = []
}
