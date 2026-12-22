import Foundation
import SwiftUI

enum DictationError: LocalizedError {
    case microphoneDenied
    case recordingFailed
    case interrupted
    case keyRejected
    case server(Int, String)
    case transport(Error)

    var errorDescription: String? {
        switch self {
        case .microphoneDenied: "Microphone access is off"
        case .keyRejected: "OpenAI rejected the key"
        default: "Couldn't transcribe"
        }
    }

    var detail: String {
        switch self {
        case .microphoneDenied: "Turn on Microphone for Duo IDE in Settings to dictate."
        case .recordingFailed: "Recording didn't start. Another app may be using the microphone."
        case .interrupted: "Recording stopped because you left the app. Nothing was sent."
        case .keyRejected: "Check that the key is still active, or replace it."
        case .server(let code, let message): "OpenAI error \(code): \(message)"
        case .transport(let e): "Couldn't reach OpenAI. \(e.localizedDescription)"
        }
    }
}

/// OpenAI speech-to-text, billed to the user's own key.
struct Transcriber: Sendable {
    static let keychainKey = "openai-key"

    var key: String
    var session: URLSession = .shared

    private struct Reply: Decodable { let text: String }
    private struct Failure: Decodable {
        struct Detail: Decodable { let message: String }
        let error: Detail
    }

    func transcribe(_ audio: Data, keywords: [String]) async throws -> String {
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(for: request(audio, keywords: keywords, boundary: UUID().uuidString))
        } catch {
            throw DictationError.transport(error)
        }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        switch status {
        case 200..<300: return try JSONDecoder().decode(Reply.self, from: data).text
        case 401: throw DictationError.keyRejected
        default:
            let message = try? JSONDecoder().decode(Failure.self, from: data).error.message
            throw DictationError.server(status, message ?? "Try again later.")
        }
    }

    func request(_ audio: Data, keywords: [String], boundary: String) -> URLRequest {
        var body = Data()
        func part(_ headers: String, _ value: Data) {
            body += Data("--\(boundary)\r\nContent-Disposition: form-data; \(headers)\r\n\r\n".utf8) + value + Data("\r\n".utf8)
        }
        part("name=\"model\"", Data("gpt-transcribe".utf8))
        for keyword in keywords { part("name=\"keywords[]\"", Data(keyword.utf8)) }
        part("name=\"file\"; filename=\"dictation.m4a\"\r\nContent-Type: audio/mp4", audio)
        body += Data("--\(boundary)--\r\n".utf8)

        var req = URLRequest(url: URL(string: "https://api.openai.com/v1/audio/transcriptions")!)
        req.httpMethod = "POST"
        req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.httpBody = body
        return req
    }

    /// Distinct identifiers in `text`, camelCase and snake_case first because speech models miss those most.
    /// Splitting on everything else keeps `<`, `>` and line breaks out; the length limit keeps out most pasted tokens and hashes.
    static func keywords(in text: String) -> [String] {
        var seen = Set<Substring>()
        let names = text.split { !($0.isLetter || $0.isNumber || $0 == "_") }
            .filter { 3...32 ~= $0.count && !$0.first!.isNumber && seen.insert($0).inserted }
        func isCompound(_ name: Substring) -> Bool { name.dropFirst().contains { $0.isUppercase || $0 == "_" } }
        // shortcut: 100 keywords, OpenAI documents no limit; raise it when they do or names in long files get missed
        return (names.filter(isCompound) + names.filter { !isCompound($0) }).prefix(100).map(String.init)
    }
}

extension String {
    /// Replaces `selection` with `dictated` and returns the cursor after it. Goes at the end when there is
    /// no selection, or when it is left over from other text and no longer fits this one.
    mutating func insert(dictated: String, at selection: TextSelection?) -> TextSelection {
        var range = endIndex..<endIndex
        if case .selection(let r)? = selection?.indices, r.upperBound <= endIndex,
           let lower = Index(r.lowerBound, within: self), let upper = Index(r.upperBound, within: self) {
            range = lower..<upper
        }
        let cursor = self[..<range.lowerBound].utf16.count + dictated.utf16.count
        replaceSubrange(range, with: dictated)
        return TextSelection(insertionPoint: Index(utf16Offset: cursor, in: self))
    }
}
