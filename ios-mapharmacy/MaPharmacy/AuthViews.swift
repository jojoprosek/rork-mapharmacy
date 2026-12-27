import SwiftUI

/// Introduction en trois pages.
struct IntroView: View {
    let done: (_ signIn: Bool) -> Void
    @State private var page = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let pages = [
        ("magnifyingglass", "Trouvez votre\nmédicament", "Voyez quelles pharmacies l'ont, sans courir de l'une à l'autre."),
        ("camera.viewfinder", "Envoyez votre\nordonnance", "Photographiez-la et choisissez votre pharmacie."),
        ("scooter", "Faites-vous\nlivrer", "Placez l'épingle devant votre porte, payez à la réception.")
    ]

    var body: some View {
        VStack(spacing: 20) {
            HStack(spacing: 10) {
                PharmacyMark(size: 36)
                Text("MaPharmacy").font(.title3.weight(.heavy))
            }
            .padding(.top, 16)

            TabView(selection: $page) {
                ForEach(pages.indices, id: \.self) { index in
                    ScrollView {
                        VStack(spacing: 24) {
                            Image(systemName: pages[index].0)
                                .font(.system(size: 76, weight: .semibold))
                                .foregroundStyle(Theme.green)
                                .symbolEffect(.bounce, value: reduceMotion ? 0 : page)
                                .frame(width: 210, height: 210)
                                .background(Theme.graphite, in: RoundedRectangle(cornerRadius: 56, style: .continuous))
                            Text(pages[index].1).font(.system(size: 34, weight: .heavy)).multilineTextAlignment(.center)
                            Text(pages[index].2).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(.horizontal, 36)
                        }
                        .padding(.top, 30)
                        .frame(maxWidth: .infinity)
                    }
                    .tag(index)
                }
            }
            .tabViewStyle(.page)
            .indexViewStyle(.page(backgroundDisplayMode: .always))

            VStack(spacing: 10) {
                Button("Continuer avec mon numéro") { done(true) }.buttonStyle(.dark)
                Button("Explorer sans compte") { done(false) }.font(.subheadline.bold()).frame(minHeight: 44)
            }
            .padding(.horizontal, 24)
        }
        .screen()
        .sensoryFeedback(.selection, trigger: page)
    }
}

/// Connexion : numéro +224 puis code reçu par SMS.
struct LoginView: View {
    @Environment(AppModel.self) private var app
    @Environment(\.dismiss) private var dismiss

    @State private var phone = ""
    @State private var code = ""
    @State private var codeSent = false
    @State private var busy = false
    @State private var error: String?
    @State private var success = false
    @FocusState private var focused: Bool

    private var digits: String {
        var value = phone.filter(\.isNumber)
        if value.count > 9 && value.hasPrefix("224") { value.removeFirst(3) }
        return String(value.prefix(9))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if success {
                        VStack(spacing: 16) {
                            Image(systemName: "checkmark.circle.fill").font(.system(size: 80)).foregroundStyle(Theme.green)
                                .symbolEffect(.bounce, options: .nonRepeating)
                            Text("Vous êtes connecté").font(.title2.weight(.heavy))
                        }
                        .frame(maxWidth: .infinity).padding(.top, 60)
                        .transition(.scale.combined(with: .opacity))
                    } else {
                        Text(codeSent ? "Entrez le code" : "Votre numéro").font(.system(size: 34, weight: .heavy))
                        Text(codeSent ? "Code à 6 chiffres envoyé au +224 \(digits)." : "Pour commander, envoyer une ordonnance ou écrire à une pharmacie.")
                            .foregroundStyle(.secondary)
                        if codeSent {
                            TextField("000000", text: $code)
                                .keyboardType(.numberPad).textContentType(.oneTimeCode)
                                .font(.system(size: 32, weight: .heavy, design: .monospaced))
                                .multilineTextAlignment(.center)
                                .focused($focused)
                                .card()
                                .onChange(of: code) { _, value in
                                    code = String(value.filter(\.isNumber).prefix(6))
                                    if code.count == 6 { Task { await verify() } }
                                }
                            Button("Modifier le numéro") { codeSent = false; code = ""; error = nil }.font(.subheadline.bold())
                        } else {
                            HStack(spacing: 12) {
                                Text("+224").font(.title3.bold())
                                TextField("6XX XX XX XX", text: $phone)
                                    .keyboardType(.phonePad).textContentType(.telephoneNumber)
                                    .font(.title3.weight(.semibold))
                                    .focused($focused)
                            }
                            .card()
                            Text("Numéro d'essai : 620 00 00 00, code 123456. Les vrais SMS seront activés plus tard.")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        if let error { Text(error).font(.subheadline).foregroundStyle(.red) }
                        Button {
                            Task { codeSent ? await verify() : await send() }
                        } label: {
                            if busy { ProgressView().tint(.white) } else { Text(codeSent ? "Valider" : "Recevoir le code") }
                        }
                        .buttonStyle(.dark)
                        .disabled(busy || (codeSent ? code.count != 6 : digits.count != 9))
                    }
                }
                .padding(24)
            }
            .screen()
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Fermer") { dismiss() } } }
            .onAppear { focused = true }
            .sensoryFeedback(.success, trigger: success)
        }
    }

    private func send() async {
        busy = true; error = nil
        defer { busy = false }
        do {
            try await app.sendCode(phone: "+224" + digits)
            codeSent = true
            focused = true
        } catch { self.error = error.localizedDescription }
    }

    private func verify() async {
        guard !busy else { return }
        busy = true; error = nil
        defer { busy = false }
        do {
            try await app.verify(phone: "+224" + digits, code: code)
            withAnimation(.bouncy) { success = true }
            try? await Task.sleep(for: .seconds(1))
            dismiss()
        } catch { self.error = error.localizedDescription; code = "" }
    }
}

/// Invitation à se connecter, là où un compte est nécessaire.
struct SignInPrompt: View {
    @State private var showLogin = false
    let text: String

    var body: some View {
        VStack(spacing: 12) {
            Text(text).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button("Me connecter") { showLogin = true }.buttonStyle(.dark)
        }
        .card()
        .sheet(isPresented: $showLogin) { LoginView() }
    }
}
