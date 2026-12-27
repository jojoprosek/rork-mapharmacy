import SwiftUI
import MapKit

/// Carte, recherche et résultats.
struct MapScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(LocationManager.self) private var location

    @State private var camera: MapCameraPosition = .region(MapFit.region([]))
    @State private var query = ""
    @State private var expanded = false
    @State private var route: [CLLocationCoordinate2D] = []
    @State private var selection: MapSelectionItem?
    @FocusState private var searchFocused: Bool

    private struct MapSelectionItem: Identifiable {
        let pharmacy: Pharmacy
        let offer: Offer?
        var id: String { pharmacy.id }
    }

    private var offers: [Offer] {
        guard let medicine = app.selectedMedicine else { return [] }
        return app.offers(for: medicine, from: location.coordinate)
    }

    private var nearby: [Pharmacy] {
        app.pharmacies.sorted { $0.distance(from: location.coordinate) < $1.distance(from: location.coordinate) }
    }

    var body: some View {
        ZStack(alignment: .top) {
            map
            if !searchFocused {
                BottomPanel(expanded: $expanded) { panel }
            }
            VStack(spacing: 8) {
                searchBar
                if searchFocused { suggestions }
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
        }
        .foregroundStyle(Theme.graphite)
        .task(id: app.selectedMedicine?.id) { await focus() }
        .task(id: location.location == nil) { await focus() }
        .sheet(item: $selection) { item in
            NavigationStack {
                PharmacyPage(pharmacy: item.pharmacy, offer: item.offer)
                    .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { selection = nil } } }
            }
        }
        .onChange(of: app.tab) { _, tab in if tab != .map { selection = nil } }
    }

    private func focus() async {
        let here = location.coordinate
        query = app.selectedMedicine?.name ?? ""
        let target = app.selectedMedicine == nil ? nearby.first : offers.first(where: \.isAvailable)?.pharmacy
        route = []
        let points = offers.isEmpty ? Array(nearby.prefix(4)).map(\.coordinate) : offers.filter(\.isAvailable).map(\.pharmacy.coordinate)
        var region = MapFit.region(points + [here])
        // Laisse la place au panneau du bas.
        region.span.latitudeDelta *= 1.7
        region.center.latitude -= region.span.latitudeDelta * 0.2
        withAnimation(.smooth(duration: 0.7)) { camera = .region(region) }
        if app.selectedMedicine != nil, let target {
            let path = await RoutePlanner.path(from: here, to: target.coordinate)
            if !Task.isCancelled { withAnimation { route = path } }
        }
    }

    private var map: some View {
        Map(position: $camera) {
            UserAnnotation()
            if route.count > 1 { MapPolyline(coordinates: route).stroke(Theme.green, style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round)) }
            if app.selectedMedicine == nil {
                ForEach(app.pharmacies) { pharmacy in
                    Annotation(pharmacy.name, coordinate: pharmacy.coordinate) {
                        Button { selection = MapSelectionItem(pharmacy: pharmacy, offer: nil) } label: { PharmacyMark(size: 36).shadow(radius: 3, y: 2) }
                    }
                }
            } else {
                ForEach(offers) { offer in
                    Annotation(offer.pharmacy.name, coordinate: offer.pharmacy.coordinate, anchor: .bottom) {
                        Button { selection = MapSelectionItem(pharmacy: offer.pharmacy, offer: offer) } label: {
                            Text(offer.isAvailable ? offer.price.gnf : "Indisponible")
                                .font(.caption.bold())
                                .foregroundStyle(offer.isAvailable ? .white : .secondary)
                                .padding(.horizontal, 11).padding(.vertical, 8)
                                .background(offer.isAvailable ? Theme.graphite : Theme.surface, in: Capsule())
                                .shadow(color: .black.opacity(0.2), radius: 4, y: 2)
                        }
                    }
                }
            }
        }
        .mapStyle(.standard(pointsOfInterest: .excludingAll))
    }

    private var searchBar: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass").font(.headline).foregroundStyle(Theme.green)
            TextField("Quel médicament ?", text: $query)
                .focused($searchFocused)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .onSubmit { if let first = app.search(query).first { choose(first) } }
            if !query.isEmpty || app.selectedMedicine != nil || searchFocused {
                Button {
                    query = ""
                    app.selectedMedicine = nil
                    searchFocused = false
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary).frame(width: 32, height: 44)
                }
                .accessibilityLabel("Effacer")
            }
        }
        .padding(.horizontal, 18).frame(height: 54)
        .background(Theme.surface, in: Capsule())
        .shadow(color: .black.opacity(0.14), radius: 12, y: 5)
    }

    @ViewBuilder
    private var suggestions: some View {
        let typed = query.trimmingCharacters(in: .whitespaces)
        let results = typed.isEmpty ? Array(app.medicines.prefix(5)) : app.search(typed)
        ScrollView {
            VStack(spacing: 0) {
                if results.isEmpty {
                    Text(app.medicines.isEmpty ? "Catalogue en cours de chargement…" : "Aucun produit trouvé.")
                        .font(.subheadline).foregroundStyle(.secondary).padding()
                }
                ForEach(results) { medicine in
                    Button { choose(medicine) } label: { MedicineLine(medicine: medicine).padding(.horizontal, 18).padding(.vertical, 12) }
                        .buttonStyle(.plain)
                }
            }
        }
        .frame(maxHeight: 340)
        .fixedSize(horizontal: false, vertical: results.count < 5)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.14), radius: 12, y: 5)
    }

    private func choose(_ medicine: Medicine) {
        query = medicine.name
        searchFocused = false
        expanded = false
        app.selectedMedicine = medicine
    }

    private var panel: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                if location.isOutsideArea {
                    Label("Vous êtes hors de Guinée : distances calculées depuis le centre de Conakry.", systemImage: "location.slash")
                        .font(.caption).foregroundStyle(.secondary)
                }
                if let medicine = app.selectedMedicine {
                    let count = offers.filter(\.isAvailable).count
                    VStack(alignment: .leading, spacing: 4) {
                        Text(medicine.title).font(.title2.weight(.heavy))
                        Text(count == 0 ? "Indisponible près de vous pour l'instant" : "Disponible dans \(count) pharmacie\(count > 1 ? "s" : "")")
                            .font(.subheadline.weight(.semibold)).foregroundStyle(count == 0 ? .secondary : Theme.green)
                    }
                    ForEach(offers) { offer in
                        Button { selection = MapSelectionItem(pharmacy: offer.pharmacy, offer: offer) } label: {
                            OfferRow(offer: offer, from: location.coordinate)
                        }
                        .buttonStyle(.tile)
                    }
                } else {
                    Text("Pharmacies proches").font(.title2.weight(.heavy))
                    if app.pharmacies.isEmpty {
                        if app.isLoading { ProgressView().frame(maxWidth: .infinity) }
                        else { Button("Réessayer") { Task { await app.loadCatalog() } }.buttonStyle(.soft) }
                    }
                    ForEach(nearby) { pharmacy in
                        Button { selection = MapSelectionItem(pharmacy: pharmacy, offer: nil) } label: { PharmacyRow(pharmacy: pharmacy) }
                            .buttonStyle(.tile)
                    }
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
    }
}

struct MedicineLine: View {
    let medicine: Medicine

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "pills.fill").foregroundStyle(Theme.green)
            VStack(alignment: .leading, spacing: 2) {
                Text(medicine.title).font(.body.weight(.semibold)).multilineTextAlignment(.leading)
                Text(medicine.form).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if medicine.needsPrescription { Pill(text: "Sur ordonnance", tint: Theme.amber) }
        }
        .contentShape(Rectangle())
    }
}

struct OfferRow: View {
    let offer: Offer
    let from: CLLocationCoordinate2D

    var body: some View {
        let distance = offer.pharmacy.distance(from: from)
        HStack(spacing: 14) {
            VStack(spacing: 0) {
                Text(distance < 3000 ? "\(distance.walkMinutes)" : String(format: "%.0f", distance / 1000)).font(.title3.weight(.heavy))
                Text(distance < 3000 ? "min à pied" : "km").font(.caption2)
            }
            .frame(width: 62, height: 58)
            .background(offer.isAvailable ? Theme.tint : Theme.canvas, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            VStack(alignment: .leading, spacing: 4) {
                Text(offer.pharmacy.name).font(.subheadline.bold()).multilineTextAlignment(.leading)
                Text("\(distance.distanceText) · \(offer.pharmacy.isOpen() ? "Ouvert" : "Fermé")").font(.caption).foregroundStyle(.secondary)
                if offer.isAvailable && offer.pharmacy.offersDelivery && distance < 40_000 {
                    Pill(text: "Livraison ~\(DeliveryEstimate(distance: distance).minutes) min", icon: "scooter", tint: Theme.coral)
                }
            }
            Spacer(minLength: 4)
            Text(offer.isAvailable ? offer.price.gnf : "Indisponible")
                .font(offer.isAvailable ? .subheadline.weight(.heavy) : .caption)
                .foregroundStyle(offer.isAvailable ? Theme.graphite : .secondary)
        }
        .card(padding: 12)
        .opacity(offer.isAvailable ? 1 : 0.6)
    }
}
