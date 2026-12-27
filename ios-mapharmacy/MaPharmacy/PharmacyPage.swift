import SwiftUI
import MapKit

/// La fiche unique d'une pharmacie.
struct PharmacyPage: View {
    @Environment(AppModel.self) private var app
    @Environment(LocationManager.self) private var location

    let pharmacy: Pharmacy
    var offer: Offer? = nil

    @State private var delivery = false

    private var distance: Double { pharmacy.distance(from: location.coordinate) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                mapHeader
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(pharmacy.name).font(.title2.weight(.heavy))
                        Text("\(pharmacy.address) · \(distance.distanceText)").font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button { app.toggleFavorite(pharmacy) } label: {
                        Image(systemName: app.isFavorite(pharmacy) ? "heart.fill" : "heart")
                            .font(.title2).foregroundStyle(Theme.green)
                            .symbolEffect(.bounce, value: app.isFavorite(pharmacy))
                            .frame(width: 44, height: 44)
                            .background(Theme.surface, in: Circle())
                    }
                    .sensoryFeedback(.selection, trigger: app.isFavorite(pharmacy))
                    .accessibilityLabel("Favori")
                }
                HStack(spacing: 6) {
                    Pill(text: pharmacy.isOpen() ? "Ouvert" : "Fermé", tint: pharmacy.isOpen() ? Theme.green : .gray)
                    Pill(text: pharmacy.hoursText, icon: "clock", tint: .gray)
                    if pharmacy.isExample { Pill(text: "Exemple", tint: Theme.graphite) }
                }

                if let offer { offerSection(offer) }

                HStack(spacing: 10) {
                    Button {
                        let item = MKMapItem(placemark: MKPlacemark(coordinate: pharmacy.coordinate))
                        item.name = pharmacy.name
                        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDefault])
                    } label: { ActionLabel(title: "Itinéraire", icon: "arrow.triangle.turn.up.right.diamond.fill") }
                        .buttonStyle(.tile)
                    CallButton(pharmacy: pharmacy)
                    NavigationLink { ChatView(pharmacy: pharmacy) } label: { ActionLabel(title: "Écrire", icon: "bubble.left.fill") }
                        .buttonStyle(.tile)
                }

                if offer == nil {
                    NavigationLink { PrescriptionView(pharmacy: pharmacy) } label: { Label("Envoyer une ordonnance", systemImage: "camera.fill") }
                        .buttonStyle(.dark)
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 24)
        }
        .screen()
        .navigationBarTitleDisplayMode(.inline)
    }

    private var mapHeader: some View {
        Map(initialPosition: .region(MKCoordinateRegion(center: pharmacy.coordinate,
                                                        span: MKCoordinateSpan(latitudeDelta: 0.008, longitudeDelta: 0.008))),
            interactionModes: []) {
            Annotation("", coordinate: pharmacy.coordinate) { PharmacyMark(size: 42).shadow(radius: 4, y: 2) }
        }
        .frame(height: 170)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func offerSection(_ offer: Offer) -> some View {
        HStack(spacing: 14) {
            Image(systemName: offer.isAvailable ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.system(size: 34))
                .foregroundStyle(offer.isAvailable ? Theme.green : .gray)
            VStack(alignment: .leading, spacing: 3) {
                Text(offer.isAvailable ? "Disponible" : "Indisponible").font(.title3.weight(.heavy))
                Text(offer.medicine.title).font(.subheadline)
                Text("Mis à jour \(offer.updatedAt.relativeFR)").font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if offer.isAvailable { Text(offer.price.gnf).font(.headline.weight(.heavy)) }
        }
        .padding(16)
        .background(offer.isAvailable ? Theme.tint : Theme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))

        if offer.isAvailable {
            if offer.medicine.needsPrescription {
                Label("Sur ordonnance : le pharmacien vérifie l'original.", systemImage: "doc.text.fill")
                    .font(.footnote.weight(.semibold))
                    .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                    .background(Theme.amber.opacity(0.16), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
            Picker("Mode", selection: $delivery) {
                Text("Retirer").tag(false)
                Text("Me faire livrer").tag(true)
            }
            .pickerStyle(.segmented)
            .sensoryFeedback(.selection, trigger: delivery)

            if !delivery {
                Text("À environ \(distance.walkMinutes) min à pied. Vous payez au comptoir : espèces, Orange Money ou MTN MoMo.")
                    .font(.subheadline).foregroundStyle(.secondary)
            } else if !pharmacy.offersDelivery {
                Text("Cette pharmacie ne livre pas pour le moment.").font(.subheadline).foregroundStyle(.secondary)
            } else if distance > 40_000 {
                Text("Vous êtes trop loin pour une livraison.").font(.subheadline).foregroundStyle(.secondary)
            } else {
                let estimate = DeliveryEstimate(distance: distance)
                Text("Frais d'environ \(estimate.fee.gnf) · \(estimate.minutes) min. Colis fermé par la pharmacie.")
                    .font(.subheadline).foregroundStyle(.secondary)
                NavigationLink { CheckoutView(offer: offer) } label: { Text("Commander avec livraison") }
                    .buttonStyle(.dark)
            }
        } else {
            Text("Fermez la fiche pour voir les autres pharmacies qui l'ont.").font(.subheadline).foregroundStyle(.secondary)
        }
    }
}
