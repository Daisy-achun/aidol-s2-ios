import Foundation
import AIdolCore

struct CompanionChatResult: Decodable {
    var ok: Bool
    var reply: String?
    var mood: String?
    var reaction: String?
    var memoryNote: String?
    var mock: Bool?
    var error: String?
}

struct AvatarGenerateResult: Decodable {
    var ok: Bool
    var imageUrl: String?
    var videoUrl: String?
    var originalVideoUrl: String?
    var cutoutUrl: String?
    var mock: Bool?
    var tip: String?
    var error: String?
    var stages: [String]?
}

struct HealthResult: Decodable {
    var ok: Bool
    var service: String?
    var chatConfigured: Bool?
    var error: String?
}

enum APIError: LocalizedError {
    case message(String)
    var errorDescription: String? {
        switch self {
        case .message(let text): return text
        }
    }
}

struct APIClient {
    var baseURL: String
    var session: URLSession = {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 900
        config.timeoutIntervalForResource = 900
        return URLSession(configuration: config)
    }()

    func endpoint(_ path: String) -> URL? {
        let trimmed = baseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, var components = URLComponents(string: trimmed) else { return nil }
        let extra = path.hasPrefix("/") ? path : "/" + path
        let basePath = components.percentEncodedPath
        if basePath.isEmpty || basePath == "/" {
            components.percentEncodedPath = extra
        } else {
            let prefix = basePath.hasSuffix("/") ? String(basePath.dropLast()) : basePath
            components.percentEncodedPath = prefix + extra
        }
        return components.url
    }

    func mediaURL(_ path: String?) -> URL? {
        guard let path, !path.isEmpty else { return nil }
        if path.hasPrefix("http://") || path.hasPrefix("https://") { return URL(string: path) }
        return endpoint(path)
    }

    func health() async throws -> HealthResult {
        try await send(path: "/api/health", method: "GET", body: nil, contentType: nil)
    }

    func chat(userId: String, message: String, history: [[String: String]], profile: [String: Any]) async throws -> CompanionChatResult {
        var payload: [String: Any] = [
            "userId": String(userId.prefix(64)),
            "message": message,
            "history": history,
        ]
        payload["profile"] = profile
        let body = try JSONSerialization.data(withJSONObject: payload)
        let result: CompanionChatResult = try await send(path: "/api/companion/chat", method: "POST", body: body, contentType: "application/json")
        if !result.ok || (result.reply ?? "").isEmpty {
            throw APIError.message(result.error ?? "对话失败")
        }
        return result
    }

    func generateAvatar(imageData: Data, filename: String, mime: String) async throws -> AvatarGenerateResult {
        let boundary = "aidol-\(UUID().uuidString)"
        var body = Data()
        func append(_ string: String) { body.append(Data(string.utf8)) }
        append("--\(boundary)\r\n")
        append("Content-Disposition: form-data; name=\"photo\"; filename=\"\(filename)\"\r\n")
        append("Content-Type: \(mime)\r\n\r\n")
        body.append(imageData)
        append("\r\n--\(boundary)--\r\n")
        let result: AvatarGenerateResult = try await send(
            path: "/api/avatar/generate",
            method: "POST",
            body: body,
            contentType: "multipart/form-data; boundary=\(boundary)"
        )
        if !result.ok {
            throw APIError.message(result.error ?? "生成失败")
        }
        return result
    }

    private func send<T: Decodable>(path: String, method: String, body: Data?, contentType: String?) async throws -> T {
        guard let url = endpoint(path) else {
            throw APIError.message("后端地址无效。请在「我的」里填写 API 根地址，例如 https://aidol-s2-api.vercel.app")
        }
        var request = URLRequest(url: url)
        request.httpMethod = method
        if let contentType { request.setValue(contentType, forHTTPHeaderField: "Content-Type") }
        request.httpBody = body
        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw APIError.message("连不上陪伴 API（\(baseURL)）。请确认后端已启动，或在「我的」里改 API 地址。")
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if let decoded = try? JSONDecoder().decode(T.self, from: data) {
            return decoded
        }
        let snippet = String(data: data.prefix(160), encoding: .utf8) ?? ""
        throw APIError.message("接口返回异常（HTTP \(status)）\(snippet.isEmpty ? "" : "：\(snippet)")")
    }
}
