import Foundation

enum APIError: LocalizedError {
    case server(String), network, decoding
    var errorDescription: String? {
        switch self {
        case .server(let m): return m
        case .network: return "Нет соединения с интернетом"
        case .decoding: return "Не удалось обработать ответ"
        }
    }
}

final class API {
    static let shared = API()
    static let base = "https://yumurta.ru"

    static let encoder: JSONEncoder = { let e = JSONEncoder(); e.keyEncodingStrategy = .convertToSnakeCase; return e }()

    private let decoder: JSONDecoder = {
        let d = JSONDecoder(); d.keyDecodingStrategy = .convertFromSnakeCase; return d
    }()

    static func imageURL(_ path: String?) -> URL? {
        guard let p = path, !p.isEmpty else { return nil }
        if p.hasPrefix("http") { return URL(string: p) }
        return URL(string: base + "/assets/uploads/" + p)
    }

    private func makeRequest(_ method: String, _ path: String, query: [String: String] = [:], body: Encodable? = nil) throws -> URLRequest {
        var comps = URLComponents(string: API.base + "/" + path)!
        if !query.isEmpty { comps.queryItems = query.map { URLQueryItem(name: $0.key, value: $0.value) } }
        var req = URLRequest(url: comps.url!)
        req.httpMethod = method
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if let token = UserDefaults.standard.string(forKey: "token") { req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
        if let body = body { req.httpBody = try Self.encoder.encode(AnyEncodable(body)) }
        return req
    }

    private func send<T: Decodable>(_ req: URLRequest, as type: T.Type) async throws -> T {
        let data: Data; let resp: URLResponse
        do { (data, resp) = try await URLSession.shared.data(for: req) } catch { throw APIError.network }
        do {
            let env = try decoder.decode(APIEnvelope<T>.self, from: data)
            if env.success == false { throw APIError.server(env.error?.message ?? "Ошибка сервера") }
            guard let payload = env.data else { throw APIError.decoding }
            return payload
        } catch let e as APIError { throw e }
        catch {
            if let http = resp as? HTTPURLResponse, http.statusCode >= 400 { throw APIError.server("Ошибка \(http.statusCode)") }
            throw APIError.decoding
        }
    }

    func get<T: Decodable>(_ path: String, query: [String: String] = [:]) async throws -> T {
        try await send(try makeRequest("GET", path, query: query), as: T.self)
    }
    func post<T: Decodable>(_ path: String, body: Encodable? = nil) async throws -> T {
        try await send(try makeRequest("POST", path, body: body), as: T.self)
    }
    func put<T: Decodable>(_ path: String, body: Encodable? = nil) async throws -> T {
        try await send(try makeRequest("PUT", path, body: body), as: T.self)
    }
    func list<T: Decodable>(_ path: String, query: [String: String] = [:]) async throws -> [T] {
        let p: ListPayload<T> = try await send(try makeRequest("GET", path, query: query), as: ListPayload<T>.self)
        return p.items
    }
    func postVoid(_ path: String, body: Encodable? = nil) async throws { _ = try await send(try makeRequest("POST", path, body: body), as: EmptyResp.self) }
    func deleteVoid(_ path: String) async throws { _ = try await send(try makeRequest("DELETE", path), as: EmptyResp.self) }
    func putVoid(_ path: String, body: Encodable? = nil) async throws { _ = try await send(try makeRequest("PUT", path, body: body), as: EmptyResp.self) }
}

struct EmptyResp: Decodable { init(from decoder: Decoder) throws {} }
struct AnyEncodable: Encodable {
    private let enc: (Encoder) throws -> Void
    init(_ wrapped: Encodable) { enc = wrapped.encode }
    func encode(to encoder: Encoder) throws { try enc(encoder) }
}
