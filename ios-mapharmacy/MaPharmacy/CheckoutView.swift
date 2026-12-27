import SwiftUI
import MapKit

struct CheckoutView: View {
    @Environment(AppModel.self) private var app
    @Environment(LocationManager.self) private var location
    let offer: Offer

    @State private var camera: MapCameraPosition = .automatic
    @State private var destination = Geo.fallback
    @State private var didSetup = false
    @State private var note = ""
    @State private var payment = PaymentMethod.orangeMoney
    @State private var photo: Data?
    @State private var ordering = false
    @State private var placed: Order?
    @State private var error: String?

    private var distance: Double { offer.pharmacy.distance(from: destination) }
    private var estimate: DeliveryEstimate { DeliveryEstimate(distance: distance) }
    private var needsPhoto: Bool { offer.medicine.needsPrescription }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if let placed { confirmation(placed) } else { form }
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
        }
        .scrollDismissesKeyboard(.interactively)
        .screen()
        .navigationTitle(placed == nil ? "Votre commande" : "")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.success, trigger: placed != nil)
        .onAppear {
            guard !didSetup else { return }
            didSetup = true
            destination = location.coordinate
            camera = .region(MKCoordinateRegion(center: location.coordinate, span: MKCoordinateSpan(latitudeDelta: 0.006, longitudeDelta: 0.006)))
        }
    }

    @ViewBuilder
    private var form: some View {
        Text("Où livrer ?").font(.headline)
        ZStack {
            Map(position: $camera) { UserAnnotation() }
                .onMapCameraChange(frequency: .onEnd) { destination = $0.region.center }
            Image(systemName: "mappin.circle.fill").font(.system(size: 38))
                .foregroundStyle(.white, Theme.graphite)
                .offset(y: -19)
                .allowsHitTesting(false)
        }
        .frame(height: 230)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        Text("Déplacez la carte pour placer l'épingle devant votre porte.").font(.caption).foregroundStyle(.secondary)

        if needsPhoto {
            Text("Ordonnance").font(.headline)
            PhotoInput(data: $photo).card()
        }

        Text("Paiement à la livraison").font(.headline)
        VStack(spacing: 2) {
            ForEach(PaymentMethod.allCases) { method in
                Button { payment = method } label: {
                    HStack(spacing: 12) {
                        Image(systemName: method.icon).foregroundStyle(Theme.green).frame(width: 30)
                        Text(method.title).font(.subheadline.weight(.semibold))
                        Spacer()
                        Image(systemName: payment == method ? "checkmark.circle.fill" : "circle")
                            .font(.title3).foregroundStyle(payment == method ? Theme.green : .gray)
                    }
                    .frame(minHeight: 46).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .card()
        .sensoryFeedback(.selection, trigger: payment)

        TextField("Note pour le livreur (portail bleu, 2e étage…)", text: $note, axis: .vertical).card()

        VStack(spacing: 10) {
            LabeledContent(offer.medicine.title, value: offer.price.gnf)
            LabeledContent("Livraison (~\(estimate.minutes) min)", value: estimate.fee.gnf)
            Divider()
            LabeledContent("Total estimé", value: (offer.price + estimate.fee).gnf).font(.headline)
        }
        .card()

        if distance > 40_000 { Text("Cette adresse est trop loin de la pharmacie.").font(.subheadline).foregroundStyle(.red) }
        if let error { Text(error).font(.subheadline).foregroundStyle(.red) }
        if app.isSignedIn {
            Button { Task { await order() } } label: {
                if ordering { ProgressView().tint(.white) } else { Text("Commander · \((offer.price + estimate.fee).gnf)") }
            }
            .buttonStyle(.dark)
            .disabled(ordering || distance > 40_000 || (needsPhoto && photo == nil))
        } else {
            SignInPrompt(text: "Connectez-vous pour commander.")
        }
    }

    private func confirmation(_ order: Order) -> some View {
        VStack(spacing: 16) {
            Image(systemName: "checkmark.circle.fill").font(.system(size: 80)).foregroundStyle(Theme.green)
                .symbolEffect(.bounce, options: .nonRepeating)
            Text("Commande enregistrée").font(.title.weight(.heavy))
            Text("Elle est en attente de la pharmacie. Aucun pharmacien ne peut encore la confirmer : son outil de gestion reste à construire.")
                .foregroundStyle(.secondary).multilineTextAlignment(.center)
            DeliveryCodeCard(code: order.deliveryCode)
            LabeledContent("Total", value: order.total.gnf).font(.headline).card()
            Button("Voir mes commandes") { app.tab = .orders }.buttonStyle(.dark)
        }
        .padding(.top, 30)
    }

    private func order() async {
        ordering = true; error = nil
        defer { ordering = false }
        do {
            let order = try await app.placeOrder(offer: offer, payment: payment, destination: destination,
                                                 note: note, prescription: needsPhoto ? photo : nil)
            withAnimation(.bouncy) { placed = order }
        } catch { self.error = error.localizedDescription }
    }
}

struct DeliveryCodeCard: View {
    let code: String

    var body: some View {
        VStack(spacing: 8) {
            Text("Code de livraison").font(.footnote.weight(.semibold)).foregroundStyle(.white.opacity(0.65))
            HStack(spacing: 10) {
                ForEach(Array(code.enumerated()), id: \.offset) { _, digit in
                    Text(String(digit)).font(.system(size: 28, weight: .heavy, design: .rounded))
                        .frame(width: 48, height: 56)
                        .background(.white.opacity(0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
            }
        }
        .foregroundStyle(.white)
        .padding(18).frame(maxWidth: .infinity)
        .background(Theme.graphite, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Code de livraison \(code.map(String.init).joined(separator: " "))")
    }
}
