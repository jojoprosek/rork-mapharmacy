import SwiftUI

struct OrdersView: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if !app.isSignedIn {
                        SignInPrompt(text: "Connectez-vous pour voir vos commandes.")
                    } else if app.orders.isEmpty {
                        EmptyState(icon: "bag", title: "Aucune commande", text: "Vos livraisons apparaîtront ici.")
                    }
                    ForEach(app.orders) { order in
                        VStack(alignment: .leading, spacing: 12) {
                            HStack {
                                Pill(text: "En attente", icon: "clock.fill", tint: Theme.coral)
                                Spacer()
                                Text(order.createdAt.relativeFR).font(.caption).foregroundStyle(.secondary)
                            }
                            Text(app.medicine(order.medicineId)?.title ?? "Produit").font(.title3.weight(.heavy))
                            Text(app.pharmacy(order.pharmacyId)?.name ?? "").font(.subheadline).foregroundStyle(.secondary)
                            LabeledContent("\(order.payment.title)", value: order.total.gnf).font(.subheadline.bold())
                            LabeledContent("Code de livraison", value: order.deliveryCode).font(.subheadline)
                            Button("Voir une démonstration du suivi") { app.demoOrder = order }.buttonStyle(.soft)
                        }
                        .card()
                    }
                }
                .padding(.horizontal, 20).padding(.vertical, 12)
            }
            .screen()
            .navigationTitle("Commandes")
            .refreshable { await app.loadAccount() }
        }
    }
}

struct ProfileView: View {
    @Environment(AppModel.self) private var app
    @State private var confirmDelete = false
    @State private var deleting = false

    var body: some View {
        NavigationStack {
            List {
                Section {
                    if app.isSignedIn {
                        LabeledContent("Mon numéro", value: app.phone.isEmpty ? "—" : "+" + app.phone.filter(\.isNumber))
                    } else {
                        Button("Me connecter") { app.showLogin = true }.font(.headline)
                    }
                }
                Section {
                    NavigationLink { HelpView() } label: { Label("Aide et questions", systemImage: "questionmark.circle") }
                    NavigationLink { FavoritesView() } label: { Label("Mes favoris", systemImage: "heart") }
                }
                Section("Vos données de santé") {
                    Text("Vos commandes, messages et ordonnances sont liés à votre compte et ne sont ni revendus ni utilisés pour de la publicité. Les recherches restent sur votre téléphone.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if app.isSignedIn {
                    Section {
                        Button("Se déconnecter") { Task { await app.signOut() } }
                        Button(deleting ? "Suppression…" : "Supprimer mon compte", role: .destructive) { confirmDelete = true }
                            .disabled(deleting)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .screen()
            .navigationTitle("Profil")
            .confirmationDialog("Supprimer votre compte ?", isPresented: $confirmDelete, titleVisibility: .visible) {
                Button("Supprimer définitivement", role: .destructive) {
                    Task {
                        deleting = true
                        await app.deleteAccount()
                        deleting = false
                    }
                }
            } message: {
                Text("Vos commandes, messages et ordonnances seront effacés.")
            }
        }
    }
}
