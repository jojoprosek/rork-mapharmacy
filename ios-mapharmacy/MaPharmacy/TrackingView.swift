import SwiftUI
import MapKit

/// Démonstration du suivi : aucun livreur réel n'est suivi.
struct TrackingView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss
    let order: Order

    @State private var camera: MapCameraPosition = .automatic
    @State private var route: [CLLocationCoordinate2D] = []
    @State private var update = TrackingUpdate(status: .confirmed, courier: nil, etaMinutes: 15)

    var body: some View {
        Map(position: $camera) {
            if route.count > 1 { MapPolyline(coordinates: route).stroke(Theme.green, lineWidth: 5) }
            if let pharmacy = app.pharmacy(order.pharmacyId) {
                Annotation("Pharmacie", coordinate: pharmacy.coordinate) { PharmacyMark(size: 36) }
            }
            Annotation("Vous", coordinate: order.destination) {
                Image(systemName: "house.circle.fill").font(.system(size: 36)).foregroundStyle(.white, Theme.graphite)
            }
            if let courier = update.courier {
                Annotation("Livreur", coordinate: courier) {
                    Image(systemName: "scooter").font(.headline).foregroundStyle(.white)
                        .frame(width: 44, height: 44).background(Theme.coral, in: Circle())
                        .overlay(Circle().stroke(.white, lineWidth: 3))
                }
            }
        }
        .safeAreaInset(edge: .top) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.down").font(.headline).frame(width: 44, height: 44).background(Theme.surface, in: Circle())
                }
                .accessibilityLabel("Fermer")
                Spacer()
                Pill(text: "Démonstration", tint: Theme.coral, filled: true)
            }
            .padding(.horizontal, 16)
        }
        .safeAreaInset(edge: .bottom) { panel }
        .foregroundStyle(Theme.graphite)
        .sensoryFeedback(.success, trigger: update.status)
        .task { await simulate() }
    }

    private var panel: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(update.status == .delivered ? "Livré" : "\(update.etaMinutes) min")
                .font(.system(size: 40, weight: .heavy)).contentTransition(.numericText())
            Text(update.status.title).font(.headline)
            HStack(spacing: 6) {
                ForEach(OrderStatus.allCases, id: \.self) { step in
                    Capsule().fill(step.step <= update.status.step ? Theme.coral : Color.gray.opacity(0.25)).frame(height: 6)
                }
            }
            HStack(spacing: 12) {
                Image(systemName: "person.fill").foregroundStyle(.white).frame(width: 46, height: 46).background(Theme.graphite, in: Circle())
                VStack(alignment: .leading) {
                    Text("Livreur d'exemple").font(.headline)
                    Text("Moto").font(.footnote).foregroundStyle(.secondary)
                }
            }
            DeliveryCodeCard(code: order.deliveryCode)
        }
        .padding(20)
        .background(Theme.canvas, in: UnevenRoundedRectangle(topLeadingRadius: 30, topTrailingRadius: 30, style: .continuous))
    }

    private func simulate() async {
        guard let pharmacy = app.pharmacy(order.pharmacyId) else { return }
        route = await RoutePlanner.path(from: pharmacy.coordinate, to: order.destination)
        camera = .region(MapFit.region([pharmacy.coordinate, order.destination], padding: 2))
        do {
            try await Task.sleep(for: .seconds(2))
            withAnimation { update = TrackingUpdate(status: .preparing, courier: pharmacy.coordinate, etaMinutes: 14) }
            try await Task.sleep(for: .seconds(3))
            let steps = 40
            for step in 0...steps {
                let point = route[(route.count - 1) * step / steps]
                withAnimation(.linear(duration: 0.5)) {
                    update = TrackingUpdate(status: .onTheWay, courier: point, etaMinutes: max(1, 12 * (steps - step) / steps))
                }
                try await Task.sleep(for: .milliseconds(500))
            }
            withAnimation { update = TrackingUpdate(status: .delivered, courier: order.destination, etaMinutes: 0) }
        } catch {
            // Écran fermé : la démonstration s'arrête.
        }
    }
}
