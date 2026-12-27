import SwiftUI

struct MessagesView: View {
    @Environment(AppModel.self) private var app

    private var conversations: [(Pharmacy, ChatMessage)] {
        app.pharmacies
            .compactMap { pharmacy in app.conversation(with: pharmacy.id).last.map { (pharmacy, $0) } }
            .sorted { $0.1.createdAt > $1.1.createdAt }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    if !app.isSignedIn {
                        SignInPrompt(text: "Connectez-vous pour écrire à une pharmacie.")
                    } else if conversations.isEmpty {
                        EmptyState(icon: "bubble.left.and.bubble.right", title: "Aucun message", text: "Écrivez à une pharmacie depuis sa fiche.")
                    }
                    ForEach(conversations, id: \.0.id) { pharmacy, message in
                        NavigationLink { ChatView(pharmacy: pharmacy) } label: {
                            HStack(spacing: 14) {
                                PharmacyMark()
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(pharmacy.name).font(.headline).multilineTextAlignment(.leading)
                                    Text(message.text).font(.subheadline).foregroundStyle(.secondary).lineLimit(2).multilineTextAlignment(.leading)
                                    Text(message.createdAt.relativeFR).font(.caption).foregroundStyle(.tertiary)
                                }
                                Spacer(minLength: 0)
                            }
                            .card(padding: 14)
                        }
                        .buttonStyle(.tile)
                    }
                }
                .padding(.horizontal, 20).padding(.vertical, 12)
            }
            .screen()
            .navigationTitle("Messages")
            .refreshable { await app.loadAccount() }
        }
    }
}

struct ChatView: View {
    @Environment(AppModel.self) private var app
    let pharmacy: Pharmacy
    @State private var draft = ""
    @State private var sending = false

    var body: some View {
        let messages = app.conversation(with: pharmacy.id)
        ScrollView {
            LazyVStack(spacing: 10) {
                Text("Vos messages sont enregistrés. La pharmacie pourra répondre quand son outil de gestion sera en service.")
                    .font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.vertical, 8)
                ForEach(messages) { message in
                    HStack {
                        if !message.fromPharmacy { Spacer(minLength: 50) }
                        Text(message.text)
                            .padding(.horizontal, 14).padding(.vertical, 10)
                            .foregroundStyle(message.fromPharmacy ? Theme.graphite : .white)
                            .background(message.fromPharmacy ? Theme.surface : Theme.graphite, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        if message.fromPharmacy { Spacer(minLength: 50) }
                    }
                }
            }
            .padding(.horizontal, 16)
        }
        .defaultScrollAnchor(.bottom)
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            Group {
                if app.isSignedIn {
                    HStack(spacing: 10) {
                        TextField("Votre message", text: $draft, axis: .vertical)
                            .lineLimit(1...4)
                            .padding(.horizontal, 16).padding(.vertical, 12)
                            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                        Button { Task { await send() } } label: {
                            Image(systemName: "arrow.up").font(.headline).foregroundStyle(.white)
                                .frame(width: 44, height: 44).background(Theme.green, in: Circle())
                        }
                        .disabled(sending || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                        .accessibilityLabel("Envoyer")
                    }
                } else {
                    SignInPrompt(text: "Connectez-vous pour écrire à cette pharmacie.")
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 10)
            .background(Theme.canvas)
        }
        .screen()
        .navigationTitle(pharmacy.name)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func send() async {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        sending = true
        defer { sending = false }
        do {
            try await app.send(text, to: pharmacy)
            draft = ""
        } catch { app.errorMessage = error.localizedDescription }
    }
}
