import SwiftUI

struct PharmaciesView: View {
    enum Filter: String, CaseIterable, Identifiable {
        case all = "Toutes"
        case open = "Ouvertes"
        case duty = "De garde"
        var id: String { rawValue }
    }

    @Environment(AppModel.self) private var app
    @Environment(LocationManager.self) private var location
    @State var filter: Filter = .all

    private var list: [Pharmacy] {
        app.pharmacies
            .filter { filter == .all || (filter == .open && $0.isOpen()) || (filter == .duty && $0.onDuty) }
            .sorted { $0.distance(from: location.coordinate) < $1.distance(from: location.coordinate) }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                Picker("Filtre", selection: $filter) {
                    ForEach(Filter.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                if filter == .duty {
                    Label("En cas d'urgence vitale, contactez les secours : l'application ne remplace pas un médecin.", systemImage: "exclamationmark.triangle.fill")
                        .font(.footnote).card(padding: 14)
                }
                ForEach(list) { pharmacy in
                    NavigationLink { PharmacyPage(pharmacy: pharmacy) } label: { PharmacyRow(pharmacy: pharmacy) }
                        .buttonStyle(.tile)
                }
                if list.isEmpty { EmptyState(icon: "moon.zzz", title: "Aucune pharmacie", text: "Aucune pharmacie pour ce filtre.") }
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
        }
        .screen()
        .navigationTitle("Pharmacies")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct FavoritesView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if app.favorites.isEmpty {
                    EmptyState(icon: "heart", title: "Aucun favori", text: "Touchez le cœur d'une pharmacie pour la retrouver ici.")
                }
                ForEach(app.favorites) { pharmacy in
                    NavigationLink { PharmacyPage(pharmacy: pharmacy) } label: { PharmacyRow(pharmacy: pharmacy) }
                        .buttonStyle(.tile)
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
        }
        .screen()
        .navigationTitle("Favoris")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct CategoriesView: View {
    var body: some View {
        List(ProductCategory.allCases) { category in
            NavigationLink { CategoryView(category: category) } label: {
                Label(category.rawValue, systemImage: category.icon).font(.headline).padding(.vertical, 8)
            }
        }
        .scrollContentBackground(.hidden)
        .screen()
        .navigationTitle("Produits")
    }
}

struct CategoryView: View {
    @Environment(AppModel.self) private var app
    let category: ProductCategory

    var body: some View {
        List(app.medicines.filter { $0.category == category.rawValue }) { medicine in
            Button { app.showOnMap(medicine) } label: { MedicineLine(medicine: medicine) }
                .buttonStyle(.plain)
        }
        .scrollContentBackground(.hidden)
        .screen()
        .navigationTitle(category.rawValue)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct TipsView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                ForEach(app.tips) { tip in
                    HStack(alignment: .top, spacing: 14) {
                        Image(systemName: tip.icon).foregroundStyle(Theme.green)
                            .frame(width: 44, height: 44).background(Theme.tint, in: Circle())
                        VStack(alignment: .leading, spacing: 5) {
                            Text(tip.title).font(.headline)
                            Text(tip.text).font(.subheadline).foregroundStyle(.secondary)
                        }
                    }
                    .card()
                }
                Text("Ces conseils généraux ne remplacent pas l'avis d'un pharmacien ou d'un médecin.")
                    .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
        }
        .screen()
        .navigationTitle("Conseils santé")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct HelpView: View {
    private let faq: [(String, String)] = [
        ("Comment trouver un médicament ?", "Ouvrez l'onglet Carte et tapez son nom. Les pharmacies qui l'ont apparaissent en premier, de la plus proche à la plus éloignée."),
        ("Pourquoi je ne vois pas la quantité en stock ?", "L'application indique seulement « Disponible » ou « Indisponible »."),
        ("Comment envoyer mon ordonnance ?", "Touchez « Photo de l'ordonnance » à l'accueil et choisissez une pharmacie."),
        ("Comment fonctionne la livraison ?", "Vous placez l'épingle devant votre porte et choisissez le paiement. Un code de livraison est à donner à la remise du colis."),
        ("Comment payer ?", "Au comptoir ou à la livraison : espèces, Orange Money ou MTN MoMo. L'application n'encaisse rien."),
        ("Qui voit mon ordonnance ?", "Elle est conservée dans un espace privé, destinée à la pharmacie choisie. Supprimer votre compte l'efface.")
    ]

    var body: some View {
        List(faq, id: \.0) { item in
            DisclosureGroup {
                Text(item.1).font(.subheadline).foregroundStyle(.secondary)
            } label: {
                Text(item.0).font(.subheadline.bold())
            }
        }
        .scrollContentBackground(.hidden)
        .screen()
        .navigationTitle("Aide")
        .navigationBarTitleDisplayMode(.inline)
    }
}
