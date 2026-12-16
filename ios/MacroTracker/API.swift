import Foundation

enum APIError: LocalizedError {
    case notConfigured
    case unauthorized
    case server(Int, String)
    case transport(Error)

    var errorDescription: String? {
        switch self {
        case .notConfigured: "Add your server address and token in Settings."
        case .unauthorized: "The server rejected the token. Check it in Settings."
        case .server(let code, let msg): "Server error \(code): \(msg)"
        case .transport(let e): "Couldn't reach the server. \(e.localizedDescription)"
        }
    }
}

/// Thin client for the Worker's /api routes. One method per route, no caching.
struct API: Sendable {
    var baseURL: URL
    var token: String
    var session: URLSession = .shared

    @MainActor static func fromSettings(_ s: Settings) -> API? {
        guard let url = URL(string: s.serverURL), !s.token.isEmpty, url.host != nil else { return nil }
        return API(baseURL: url, token: s.token)
    }

    func day(_ date: String) async throws -> Day {
        try await send("GET", "/api/day", query: [("date", date)])
    }

    func days(from: String, to: String) async throws -> DaysResponse {
        try await send("GET", "/api/days", query: [("from", from), ("to", to)])
    }

    func create(_ input: EntryInput) async throws -> Entry {
        try await send("POST", "/api/entries", body: JSONEncoder().encode(input))
    }

    func update(_ id: Int, _ input: EntryInput) async throws -> Entry {
        try await send("PATCH", "/api/entries/\(id)", body: JSONEncoder().encode(input))
    }

    func delete(_ id: Int) async throws {
        let _: Entry = try await send("DELETE", "/api/entries/\(id)")
    }

    func targets() async throws -> Macros? {
        try await send("GET", "/api/targets")
    }

    func setTargets(_ t: Macros) async throws -> Macros {
        try await send("PUT", "/api/targets", body: JSONEncoder().encode(t))
    }

    func foods(query: String) async throws -> [SavedFood] {
        try await send("GET", "/api/foods", query: [("q", query), ("limit", "100")])
    }

    private func send<Out: Decodable>(_ method: String, _ path: String, query: [(String, String)] = [], body: Data? = nil) async throws -> Out {
        // String-join so a pasted address with a trailing slash doesn't become "//api".
        var base = baseURL.absoluteString
        while base.hasSuffix("/") { base.removeLast() }
        var components = URLComponents(string: base + path)!
        if !query.isEmpty { components.queryItems = query.map { URLQueryItem(name: $0.0, value: $0.1) } }
        var req = URLRequest(url: components.url!)
        req.httpMethod = method
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = body
        }
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(for: req)
        } catch {
            throw APIError.transport(error)
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        switch status {
        case 200..<300:
            // GET /api/targets returns a bare `null` before targets are set; Optional decodes it.
            return try JSONDecoder().decode(Out.self, from: data)
        case 401:
            throw APIError.unauthorized
        default:
            throw APIError.server(status, String(decoding: data, as: UTF8.self))
        }
    }
}
