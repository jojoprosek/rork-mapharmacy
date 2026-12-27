import SwiftUI
import MapKit

struct Pill: View {
    let text: String
    var icon: String? = nil
    var tint = Theme.green
    var filled = false

    var body: some View {
        HStack(spacing: 5) {
            if let icon { Image(systemName: icon).imageScale(.small) }
            Text(text).lineLimit(1)
        }
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .foregroundStyle(filled ? Color.white : Theme.graphite)
        .background(filled ? tint : tint.opacity(0.16), in: Capsule())
    }
}

struct PharmacyMark: View {
    var size: CGFloat = 48

    var body: some View {
        Image(systemName: "cross.fill")
            .font(.system(size: size * 0.42, weight: .heavy))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(Theme.green, in: RoundedRectangle(cornerRadius: size * 0.32, style: .continuous))
    }
}

struct EmptyState: View {
    let icon: String
    let title: String
    let text: String

    var body: some View {
        ContentUnavailableView(title, systemImage: icon, description: Text(text))
            .padding(.top, 60)
    }
}

/// Appelle la pharmacie ; les fiches d'exemple n'ont pas de vrai numéro.
struct CallButton: View {
    let pharmacy: Pharmacy
    @Environment(\.openURL) private var openURL
    @State private var showExample = false

    var body: some View {
        Button {
            if pharmacy.isExample { showExample = true }
            else if let url = URL(string: "tel://" + pharmacy.phone.filter { $0.isNumber || $0 == "+" }) { openURL(url) }
        } label: {
            ActionLabel(title: "Appeler", icon: "phone.fill")
        }
        .buttonStyle(.tile)
        .alert("Pharmacie d'exemple", isPresented: $showExample) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Cette fiche sert à la démonstration : son numéro n'est pas joignable.")
        }
    }
}

struct ActionLabel: View {
    let title: String
    let icon: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon).font(.title3.weight(.semibold)).foregroundStyle(Theme.green)
            Text(title).font(.footnote.weight(.semibold)).foregroundStyle(Theme.graphite)
        }
        .frame(maxWidth: .infinity, minHeight: 72)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }
}

struct PharmacyRow: View {
    @Environment(AppModel.self) private var app
    @Environment(LocationManager.self) private var location
    let pharmacy: Pharmacy

    var body: some View {
        let open = pharmacy.isOpen()
        HStack(spacing: 14) {
            PharmacyMark()
            VStack(alignment: .leading, spacing: 5) {
                Text(pharmacy.name).font(.headline).multilineTextAlignment(.leading)
                Text("\(pharmacy.distance(from: location.coordinate).distanceText) · \(pharmacy.address)")
                    .font(.footnote).foregroundStyle(.secondary).lineLimit(1)
                HStack(spacing: 6) {
                    Pill(text: open ? "Ouvert" : "Fermé", tint: open ? Theme.green : .gray)
                    if pharmacy.onDuty { Pill(text: "De garde", icon: "moon.fill", tint: Theme.graphite) }
                }
            }
            Spacer(minLength: 4)
            if app.isFavorite(pharmacy) { Image(systemName: "heart.fill").foregroundStyle(Theme.green) }
            Image(systemName: "chevron.right").font(.footnote.bold()).foregroundStyle(.tertiary)
        }
        .card(padding: 14)
    }
}

// MARK: - Panneau coulissant de la carte

struct BottomPanel<Content: View>: View {
    @Binding var expanded: Bool
    @ViewBuilder let content: Content
    @GestureState private var drag: CGFloat = 0

    var body: some View {
        GeometryReader { geo in
            let low = min(geo.size.height * 0.45, 380)
            let high = geo.size.height * 0.86
            let height = min(max((expanded ? high : low) - drag, 150), high)
            VStack(spacing: 0) {
                Capsule().fill(.secondary.opacity(0.35)).frame(width: 40, height: 5)
                    .frame(maxWidth: .infinity, minHeight: 26)
                    .contentShape(Rectangle())
                    .gesture(DragGesture()
                        .updating($drag) { value, state, _ in state = value.translation.height }
                        .onEnded { expanded = $0.predictedEndTranslation.height < 0 })
                    .onTapGesture { expanded.toggle() }
                    .accessibilityLabel(expanded ? "Réduire la liste" : "Agrandir la liste")
                content
            }
            .frame(height: height, alignment: .top)
            .background(Theme.canvas, in: UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30, style: .continuous))
            .clipShape(UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30, style: .continuous))
            .shadow(color: .black.opacity(0.14), radius: 16, y: -4)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .animation(.snappy, value: expanded)
        }
    }
}

// MARK: - Cartes et itinéraires

enum MapFit {
    static func region(_ coordinates: [CLLocationCoordinate2D], padding: Double = 1.6) -> MKCoordinateRegion {
        guard !coordinates.isEmpty else {
            return MKCoordinateRegion(center: Geo.fallback, span: MKCoordinateSpan(latitudeDelta: 0.05, longitudeDelta: 0.05))
        }
        let lats = coordinates.map(\.latitude), lons = coordinates.map(\.longitude)
        let minLat = lats.min() ?? 0, maxLat = lats.max() ?? 0, minLon = lons.min() ?? 0, maxLon = lons.max() ?? 0
        return MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2),
            span: MKCoordinateSpan(latitudeDelta: max((maxLat - minLat) * padding, 0.012),
                                   longitudeDelta: max((maxLon - minLon) * padding, 0.012)))
    }
}

/// Itinéraire routier d'Apple Plans, ou ligne droite à défaut.
enum RoutePlanner {
    static func path(from a: CLLocationCoordinate2D, to b: CLLocationCoordinate2D) async -> [CLLocationCoordinate2D] {
        let request = MKDirections.Request()
        request.source = MKMapItem(placemark: MKPlacemark(coordinate: a))
        request.destination = MKMapItem(placemark: MKPlacemark(coordinate: b))
        request.transportType = .automobile
        if let route = try? await MKDirections(request: request).calculate().routes.first {
            let count = route.polyline.pointCount
            var coords = [CLLocationCoordinate2D](repeating: CLLocationCoordinate2D(), count: count)
            route.polyline.getCoordinates(&coords, range: NSRange(location: 0, length: count))
            return coords
        }
        return (0...60).map { i in
            let t = Double(i) / 60
            return CLLocationCoordinate2D(latitude: a.latitude + (b.latitude - a.latitude) * t,
                                          longitude: a.longitude + (b.longitude - a.longitude) * t)
        }
    }
}
