import Foundation

final class ChatStreamRequest: NSObject, URLSessionDataDelegate, @unchecked Sendable {
    private let request: URLRequest
    private let onDelta: @Sendable (String) -> Void
    private let completion: @Sendable (Result<String, Error>) -> Void
    private var session: URLSession?
    private var task: URLSessionDataTask?
    private var statusCode = 0
    private var responseData = Data()
    private var lineBuffer = ""
    private var accumulated = ""
    private var didComplete = false

    init(
        request: URLRequest,
        onDelta: @escaping @Sendable (String) -> Void,
        completion: @escaping @Sendable (Result<String, Error>) -> Void
    ) {
        self.request = request
        self.onDelta = onDelta
        self.completion = completion
    }

    func start() {
        let session = URLSession(configuration: .default, delegate: self, delegateQueue: nil)
        self.session = session
        let task = session.dataTask(with: request)
        self.task = task
        task.resume()
    }

    func cancel() {
        didComplete = true
        task?.cancel()
        session?.invalidateAndCancel()
    }

    func urlSession(
        _ session: URLSession,
        dataTask: URLSessionDataTask,
        didReceive response: URLResponse,
        completionHandler: @escaping (URLSession.ResponseDisposition) -> Void
    ) {
        statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
        completionHandler(.allow)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
        guard (200..<300).contains(statusCode) else {
            responseData.append(data)
            return
        }

        guard let chunk = String(data: data, encoding: .utf8) else {
            return
        }

        lineBuffer += chunk
        consumeBufferedLines()
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        defer {
            session.finishTasksAndInvalidate()
            self.session = nil
            self.task = nil
        }

        if let error {
            finish(.failure(error))
            return
        }

        guard (200..<300).contains(statusCode) else {
            let text = String(data: responseData, encoding: .utf8) ?? "HTTP \(statusCode)"
            finish(.failure(LMStudioClient.ClientError.http(statusCode, text)))
            return
        }

        if !lineBuffer.isEmpty {
            consumeLine(lineBuffer)
            lineBuffer = ""
        }

        finish(.success(accumulated.trimmingCharacters(in: .whitespacesAndNewlines)))
    }

    private func consumeBufferedLines() {
        while let newline = lineBuffer.firstIndex(of: "\n") {
            let line = String(lineBuffer[..<newline])
            lineBuffer.removeSubrange(...newline)
            consumeLine(line)
        }
    }

    private func consumeLine(_ rawLine: String) {
        guard let delta = LMStudioClient.deltaText(fromStreamLine: rawLine) else {
            return
        }

        accumulated += delta
        onDelta(delta)
    }

    private func finish(_ result: Result<String, Error>) {
        guard !didComplete else {
            return
        }

        didComplete = true
        completion(result)
    }
}


final class LMStudioClient {
    private let baseURL: URL
    private let model: String
    private let token: String

    init(baseURL: String, model: String, token: String) {
        self.baseURL = Self.normalizedBaseURL(from: baseURL)
        self.model = model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "local-model" : model
        self.token = token.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func normalizedBaseURL(from rawValue: String) -> URL {
        let fallback = URL(string: "http://127.0.0.1:1234/v1")!
        let raw = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !raw.isEmpty, var components = URLComponents(string: raw) else {
            return fallback
        }

        if components.scheme == nil {
            components.scheme = "http"
        }

        let path = components.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if path.isEmpty {
            components.path = "/v1"
        } else if path == "api/v1" {
            components.path = "/v1"
        } else if path.hasSuffix("/chat/completions") {
            let basePath = path.replacingOccurrences(of: "/chat/completions", with: "")
            components.path = "/" + (basePath.isEmpty ? "v1" : basePath)
        }

        return components.url ?? fallback
    }

    func listModels(completion: @escaping @Sendable (Result<[String], Error>) -> Void) {
        var request = URLRequest(url: baseURL.appendingPathComponent("models"))
        applyHeaders(to: &request)

        URLSession.shared.dataTask(with: request) { data, _, error in
            if let error {
                completion(.failure(error))
                return
            }

            guard let data else {
                completion(.failure(ClientError.emptyResponse))
                return
            }

            do {
                let object = try JSONSerialization.jsonObject(with: data) as? [String: Any]
                let entries = object?["data"] as? [[String: Any]] ?? []
                let models = entries.compactMap { $0["id"] as? String }
                completion(.success(models))
            } catch {
                completion(.failure(error))
            }
        }.resume()
    }

    @discardableResult
    func chatStream(
        question: String,
        screenshotJPEG: Data?,
        onDelta: @escaping @Sendable (String) -> Void,
        completion: @escaping @Sendable (Result<String, Error>) -> Void
    ) -> ChatStreamRequest? {
        var request = URLRequest(url: baseURL.appendingPathComponent("chat/completions"))
        request.httpMethod = "POST"
        applyHeaders(to: &request)

        let system = """
        你是一个帮助用户学习软件操作的桌面学习伙伴。回答要直接、分步骤、简洁，优先指出用户当前界面中最可能需要点击或理解的地方。不要编造看不见的细节；如果截图信息不足，请说明需要用户补充什么。
        输出必须是纯文本，不要使用 Markdown。不要使用星号、反引号、井号、加粗、斜体或项目符号。列表请使用“1. 2. 3.”这种普通编号。
        """

        let userContent: Any
        if let screenshotJPEG {
            let image = screenshotJPEG.base64EncodedString()
            userContent = [
                ["type": "text", "text": question],
                ["type": "image_url", "image_url": ["url": "data:image/jpeg;base64,\(image)"]]
            ]
        } else {
            userContent = question
        }

        let body: [String: Any] = [
            "model": model,
            "messages": [
                ["role": "system", "content": system],
                ["role": "user", "content": userContent]
            ],
            "temperature": 0.25,
            "max_tokens": 900,
            "stream": true
        ]

        do {
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        } catch {
            completion(.failure(error))
            return nil
        }

        let stream = ChatStreamRequest(request: request, onDelta: onDelta, completion: completion)
        stream.start()
        return stream
    }

    fileprivate static func deltaText(fromStreamLine rawLine: String) -> String? {
        let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else {
            return nil
        }

        let payload: String
        if line.hasPrefix("data:") {
            payload = String(line.dropFirst(5)).trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            payload = line
        }

        guard payload != "[DONE]",
              let data = payload.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }

        if let choices = object["choices"] as? [[String: Any]],
           let first = choices.first {
            let delta = first["delta"] as? [String: Any]
            let message = first["message"] as? [String: Any]
            return textValue(in: delta)
                ?? textValue(in: message)
                ?? first["text"] as? String
        }

        return textValue(in: object)
    }

    fileprivate static func textValue(in object: [String: Any]?) -> String? {
        guard let object else {
            return nil
        }

        for key in ["content", "reasoning_content", "reasoning", "text"] {
            if let text = object[key] as? String, !text.isEmpty {
                return text
            }
        }

        if let content = object["content"] as? [[String: Any]] {
            return content.compactMap { item in
                item["text"] as? String
            }.joined()
        }

        return nil
    }

    private func applyHeaders(to request: inout URLRequest) {
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if !token.isEmpty {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }
    }

    enum ClientError: LocalizedError {
        case emptyResponse
        case http(Int, String)

        var errorDescription: String? {
            switch self {
            case .emptyResponse:
                return "服务器没有返回内容。"
            case .http(let status, let text):
                return "HTTP \(status): \(text)"
            }
        }
    }
}
