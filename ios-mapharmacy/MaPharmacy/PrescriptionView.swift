import SwiftUI

struct PrescriptionView: View {
    @Environment(AppModel.self) private var app
    @Environment(LocationManager.self) private var location
    @Environment(\.dismiss) private var dismiss

    @State var pharmacy: Pharmacy? = nil
    @State private var photo: Data?
    @State private var delivery = true
    @State private var note = ""
    @State private var sending = false
    @State private var sent = false
    @State private var error: String?

    private var choices: [Pharmacy] {
        app.pharmacies.sorted {
            let a = app.isFavorite($0), b = app.isFavorite($1)
            if a != b { return a }
            return $0.distance(from: location.coordinate) < $1.distance(from: location.coordinate)
        }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if sent {
                    VStack(spacing: 14) {
                        Image(systemName: "checkmark.circle.fill").font(.system(size: 80)).foregroundStyle(Theme.green)
                            .symbolEffect(.bounce, options: .nonRepeating)
                        Text("Ordonnance envoyée").font(.title.weight(.heavy))
                        Text("Elle est enregistrée « en attente » pour \(pharmacy?.name ?? "la pharmacie"). Les réponses des pharmacies arriveront avec leur outil de gestion.")
                            .foregroundStyle(.secondary).multilineTextAlignment(.center)
                        Button("Voir mes messages") { dismiss(); app.tab = .messages }.buttonStyle(.dark)
                        Button("Terminer") { dismiss() }.buttonStyle(.soft)
                    }
                    .padding(.top, 50)
                } else {
                    Text("1. Photo").font(.headline)
                    PhotoInput(data: $photo).card()
                    Text("2. Pharmacie").font(.headline)
                    VStack(spacing: 4) {
                        ForEach(choices) { item in
                            Button { pharmacy = item } label: {
                                HStack {
                                    VStack(alignment: .leading) {
                                        Text(item.name).font(.subheadline.bold()).multilineTextAlignment(.leading)
                                        Text(item.distance(from: location.coordinate).distanceText + " · " + (item.isOpen() ? "Ouvert" : "Fermé"))
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    Spacer()
                                    Image(systemName: pharmacy?.id == item.id ? "checkmark.circle.fill" : "circle")
                                        .font(.title3).foregroundStyle(pharmacy?.id == item.id ? Theme.green : .gray)
                                }
                                .padding(.vertical, 8).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .card()
                    Text("3. Retrait ou livraison").font(.headline)
                    Picker("Mode", selection: $delivery) {
                        Text("Livraison").tag(true)
                        Text("Retrait sur place").tag(false)
                    }
                    .pickerStyle(.segmented)
                    TextField("Message (facultatif)", text: $note, axis: .vertical).card()
                    Label("Votre ordonnance est conservée dans un espace privé, destinée à la pharmacie choisie.", systemImage: "lock.shield.fill")
                        .font(.caption).foregroundStyle(.secondary)
                    if let error { Text(error).font(.subheadline).foregroundStyle(.red) }
                    if app.isSignedIn {
                        Button { Task { await send() } } label: {
                            if sending { ProgressView().tint(.white) } else { Text("Envoyer à la pharmacie") }
                        }
                        .buttonStyle(.dark)
                        .disabled(photo == nil || pharmacy == nil || sending)
                    } else {
                        SignInPrompt(text: "Connectez-vous pour envoyer votre ordonnance.")
                    }
                }
            }
            .padding(.horizontal, 20).padding(.vertical, 12)
        }
        .scrollDismissesKeyboard(.interactively)
        .screen()
        .navigationTitle("Mon ordonnance")
        .navigationBarTitleDisplayMode(.inline)
        .sensoryFeedback(.success, trigger: sent)
    }

    private func send() async {
        guard let photo, let pharmacy else { return }
        sending = true; error = nil
        defer { sending = false }
        do {
            try await app.sendPrescription(photo, to: pharmacy, delivery: delivery, note: note)
            withAnimation(.bouncy) { sent = true }
        } catch { self.error = error.localizedDescription }
    }
}
