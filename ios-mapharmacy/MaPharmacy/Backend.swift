import Foundation
import Security

nonisolated struct APIError: LocalizedError {
    let message: String
    var status = 0
    var errorDescription: String? { message }
}

nonisolated struct Session: Codable, Sendable {
    struct User: Codable, Sendable {
        let id: String
        let phone: String?
    }
    var accessToken: String
    var refreshToken: String
    var expiresIn: Int
    var user: User
    var expiresAt: Date?
}

/// Accès direct à la base en ligne (Supabase) avec URLSession, sans bibliothèque.
final class Backend {
    private(set) var session: Session? = Keychain.load()

    private var base: String { Config.EXPO_PUBLIC_SUPABASE_URL }
    private var key: String { Config.EXPO_PUBLIC_SUPABASE_ANON_KEY }

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            // Retire les microsecondes, non lues par le format ISO 8601 standard.
            let clean = text.replacingOccurrences(of: #"\.\d+"#, with: "", options: .regularExpression)
            guard let date = ISO8601DateFormatter().date(from: clean) else {
                throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Date: \(text)"))
            }
            return date
        }
        return decoder
    }()

    // MARK: Connexion par SMS

    func sendCode(phone: String) async throws {
        _ = try await request("auth/v1/otp", method: "POST", json: ["phone": phone], authorized: false)
    }

    func verify(phone: String, code: String) async throws {
        let data = try await request("auth/v1/verify", method: "POST", json: ["type": "sms", "phone": phone, "token": code], authorized: false)
        try store(data)
    }

    func signOut() async {
        if session != nil { _ = try? await request("auth/v1/logout?scope=local", method: "POST") }
        clearSession()
    }

    func clearSession() {
        session = nil
        Keychain.save(nil)
    }

    private func store(_ data: Data) throws {
        var new = try Self.decoder.decode(Session.self, from: data)
        new.expiresAt = Date().addingTimeInterval(Double(new.expiresIn - 60))
        session = new
        Keychain.save(new)
    }

    private var refreshTask: Task<Void, Error>?

    private func refreshIfNeeded() async throws {
        guard let session, (session.expiresAt ?? .distantPast) < .now else { return }
        if let refreshTask { return try await refreshTask.value }
        let task = Task {
            do {
                let data = try await request("auth/v1/token?grant_type=refresh_token", method: "POST",
                                             json: ["refresh_token": session.refreshToken], authorized: false)
                try store(data)
            } catch let error as APIError where (400..<500).contains(error.status) {
                clearSession()
                throw APIError(message: "Votre session a expiré. Reconnectez-vous.")
            }
        }
        refreshTask = task
        defer { refreshTask = nil }
        try await task.value
    }

    // MARK: Données

    func get<T: Decodable>(_ path: String) async throws -> T {
        try Self.decoder.decode(T.self, from: try await request("rest/v1/" + path))
    }

    func insert<T: Decodable>(_ table: String, _ values: [String: Any]) async throws -> T {
        let data = try await request("rest/v1/" + table, method: "POST", json: values, headers: ["Prefer": "return=representation"])
        guard let first = try Self.decoder.decode([T].self, from: data).first else { throw APIError(message: "Réponse vide du serveur.") }
        return first
    }

    /// Envoie la photo dans le dossier privé de l'utilisateur.
    func uploadPrescription(_ jpeg: Data) async throws -> String {
        try await refreshIfNeeded()
        guard let userID = session?.user.id else { throw APIError(message: "Connectez-vous pour envoyer une ordonnance.") }
        let path = "\(userID)/\(UUID().uuidString.lowercased()).jpg"
        _ = try await request("storage/v1/object/prescriptions/" + path, method: "POST", body: jpeg, headers: ["Content-Type": "image/jpeg"])
        return path
    }

    func deleteAccount() async throws {
        try await refreshIfNeeded()
        guard let userID = session?.user.id else { return }
        struct Object: Decodable { let name: String }
        while true {
            let data = try await request("storage/v1/object/list/prescriptions", method: "POST", json: ["prefix": userID, "limit": 100])
            let files = try Self.decoder.decode([Object].self, from: data)
            if files.isEmpty { break }
            let removed = try await request("storage/v1/object/prescriptions", method: "DELETE",
                                            json: ["prefixes": files.map { "\(userID)/\($0.name)" }])
            if try Self.decoder.decode([Object].self, from: removed).isEmpty {
                throw APIError(message: "Impossible d'effacer vos ordonnances. Réessayez.")
            }
        }
        _ = try await request("rest/v1/rpc/delete_account", method: "POST", json: [:])
        clearSession()
    }

    private func request(_ path: String, method: String = "GET", json: [String: Any]? = nil, body: Data? = nil,
                         headers: [String: String] = [:], authorized: Bool = true) async throws -> Data {
        if authorized { try await refreshIfNeeded() }
        guard let url = URL(string: base + "/" + path) else { throw APIError(message: "Service non configuré.") }
        var request = URLRequest(url: url, timeoutInterval: 20)
        request.httpMethod = method
        request.setValue(key, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(authorized ? session?.accessToken ?? key : key)", forHTTPHeaderField: "Authorization")
        if let json {
            request.httpBody = try JSONSerialization.data(withJSONObject: json)
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        if let body { request.httpBody = body }
        headers.forEach { request.setValue($1, forHTTPHeaderField: $0) }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await URLSession.shared.data(for: request)
        } catch {
            throw APIError(message: "Connexion impossible. Vérifiez votre réseau.")
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(status) else {
            let object = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
            throw APIError(message: Self.french(object, status: status), status: status)
        }
        return data
    }

    private static func french(_ object: [String: Any]?, status: Int) -> String {
        switch object?["error_code"] as? String {
        case "otp_expired": return "Code incorrect ou expiré."
        case "sms_send_failed", "phone_provider_disabled":
            return "L'envoi de SMS n'est pas encore activé. Utilisez le numéro d'essai."
        case "over_sms_send_rate_limit", "over_request_rate_limit": return "Trop de demandes. Patientez une minute."
        default: break
        }
        // Les refus de la base (règles de commande) sont déjà rédigés en français.
        if object?["code"] as? String == "P0001", let message = object?["message"] as? String { return message }
        return "Le service ne répond pas (erreur \(status)). Réessayez."
    }
}

nonisolated enum Keychain {
    private static let query: [String: Any] = [kSecClass as String: kSecClassGenericPassword,
                                               kSecAttrService as String: "mapharmacy.session"]

    static func save(_ session: Session?) {
        SecItemDelete(query as CFDictionary)
        guard let session, let data = try? JSONEncoder().encode(session) else { return }
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
    }

    static func load() -> Session? {
        var item = query
        item[kSecReturnData as String] = true
        var result: AnyObject?
        guard SecItemCopyMatching(item as CFDictionary, &result) == errSecSuccess, let data = result as? Data else { return nil }
        return try? JSONDecoder().decode(Session.self, from: data)
    }
}
