import SwiftUI

struct HubView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Bonjour").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary)
                        Text("Trouvez votre\nmédicament.").font(.system(size: 36, weight: .heavy))
                    }
                    .padding(.top, 8)

                    Button { app.selectedMedicine = nil; app.tab = .map } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "magnifyingglass").font(.headline).foregroundStyle(Theme.green)
                            Text("Rechercher un médicament…").foregroundStyle(.secondary)
                            Spacer()
                        }
                        .padding(.horizontal, 20).frame(height: 56)
                        .background(Theme.surface, in: Capsule())
                    }
                    .buttonStyle(.tile)

                    if app.isOffline {
                        Button { Task { await app.loadCatalog() } } label: {
                            Label("Connexion faible : derniers résultats affichés. Réessayer", systemImage: "wifi.slash")
                                .font(.footnote.weight(.semibold))
                        }
                    }

                    NavigationLink { PrescriptionView() } label: { prescriptionCard }.buttonStyle(.tile)

                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                        NavigationLink { PharmaciesView() } label: { tile("Pharmacies", "Autour de vous", "mappin.and.ellipse") }
                        NavigationLink { PharmaciesView(filter: .duty) } label: { tile("De garde 24 h", "La nuit aussi", "moon.stars.fill") }
                        NavigationLink { CategoriesView() } label: { tile("Produits", "Par catégorie", "pills.fill") }
                        NavigationLink { FavoritesView() } label: {
                            tile("Favoris", "\(app.favorites.count) pharmacie\(app.favorites.count > 1 ? "s" : "")", "heart.fill")
                        }
                    }
                    .buttonStyle(.tile)

                    if let tip = app.tips.first {
                        NavigationLink { TipsView() } label: {
                            HStack(spacing: 14) {
                                Image(systemName: "leaf.fill").foregroundStyle(Theme.green)
                                    .frame(width: 44, height: 44).background(Theme.tint, in: Circle())
                                VStack(alignment: .leading, spacing: 2) {
                                    Text("Conseils santé").font(.headline)
                                    Text(tip.title).font(.footnote).foregroundStyle(.secondary)
                                }
                                Spacer()
                                Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(.tertiary)
                            }
                            .card(padding: 14)
                        }
                        .buttonStyle(.tile)
                    }

                    if let order = app.orders.first {
                        Button { app.tab = .orders } label: {
                            HStack(spacing: 12) {
                                Image(systemName: "shippingbox.fill")
                                VStack(alignment: .leading) {
                                    Text("Commande en attente").font(.headline)
                                    Text(app.medicine(order.medicineId)?.title ?? "").font(.footnote)
                                }
                                Spacer()
                                Text("Voir").font(.subheadline.bold())
                            }
                            .foregroundStyle(.white)
                            .padding(16)
                            .background(Theme.coral, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                        }
                        .buttonStyle(.tile)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 24)
            }
            .screen()
            .toolbar(.hidden, for: .navigationBar)
            .refreshable { await app.loadCatalog(); await app.loadAccount() }
        }
    }

    private var prescriptionCard: some View {
        HStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Photo de\nl'ordonnance").font(.title2.weight(.heavy))
                Text("La pharmacie prépare tout.").font(.footnote).foregroundStyle(.white.opacity(0.65))
                Label("Envoyer", systemImage: "arrow.up.right")
                    .font(.subheadline.bold()).foregroundStyle(Theme.graphite)
                    .padding(.horizontal, 16).padding(.vertical, 10)
                    .background(Theme.green, in: Capsule())
            }
            .foregroundStyle(.white)
            Spacer(minLength: 0)
            Image(systemName: "viewfinder")
                .font(.system(size: 92, weight: .ultraLight))
                .foregroundStyle(Theme.green)
                .shadow(color: Theme.green.opacity(0.8), radius: 12)
                .overlay { Image(systemName: "doc.text.fill").font(.system(size: 34)).foregroundStyle(.white) }
                .phaseAnimator(reduceMotion ? [1.0] : [1.0, 1.06]) { view, scale in view.scaleEffect(scale) } animation: { _ in .easeInOut(duration: 1.6) }
                .accessibilityHidden(true)
        }
        .padding(20)
        .background(Theme.graphite, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private func tile(_ title: String, _ subtitle: String, _ icon: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: icon).font(.title3.weight(.semibold)).foregroundStyle(Theme.green)
                .frame(width: 44, height: 44).background(Theme.tint, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline).lineLimit(1).minimumScaleFactor(0.8)
                Text(subtitle).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
        }
        .card()
    }
}
