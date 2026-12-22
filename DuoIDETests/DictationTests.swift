import Foundation
import SwiftUI
import Testing
@testable import DuoIDE

struct DictationTests {
    @Test func multipartRequest() {
        let req = Transcriber(key: "fake").request(Data("AUDIO".utf8), keywords: ["baseURL", "user_id"], boundary: "B")
        #expect(req.url?.absoluteString == "https://api.openai.com/v1/audio/transcriptions")
        #expect(req.httpMethod == "POST")
        #expect(req.value(forHTTPHeaderField: "Authorization") == "Bearer fake")
        #expect(req.value(forHTTPHeaderField: "Content-Type") == "multipart/form-data; boundary=B")
        #expect(String(decoding: req.httpBody ?? Data(), as: UTF8.self) == [
            "--B", "Content-Disposition: form-data; name=\"model\"", "", "gpt-transcribe",
            "--B", "Content-Disposition: form-data; name=\"keywords[]\"", "", "baseURL",
            "--B", "Content-Disposition: form-data; name=\"keywords[]\"", "", "user_id",
            "--B", "Content-Disposition: form-data; name=\"file\"; filename=\"dictation.m4a\"", "Content-Type: audio/mp4", "", "AUDIO",
            "--B--", "",
        ].joined(separator: "\r\n"))
    }

    @Test func keywords() {
        let code = "let baseURL: Array<Token>\r\nbaseURL.user_id = 123abc ?? x\nghp_\(String(repeating: "a", count: 36))"
        #expect(Transcriber.keywords(in: code) == ["baseURL", "user_id", "let", "Array", "Token"])
        #expect(Transcriber.keywords(in: (0..<500).map { "name\($0)" }.joined(separator: " ")).count == 100)
        #expect(Transcriber.keywords(in: "").isEmpty)
    }

    @Test func replyAndRejectedKey() async throws {
        let session = FixtureProtocol.session()
        #expect(try await Transcriber(key: "fake", session: session).transcribe(Data(), keywords: []) == "dictatedText")
        await #expect {
            try await Transcriber(key: "rejected", session: session).transcribe(Data(), keywords: [])
        } throws: { if case DictationError.keyRejected = $0 { true } else { false } }
    }

    @Test func insertsAtCursorOverSelectionOrAtEnd() {
        var text = "é👍 = old;"
        var cursor = text.insert(dictated: "new", at: TextSelection(range: text.range(of: "old")!))
        #expect(text == "é👍 = new;")
        cursor = text.insert(dictated: "er", at: cursor)   // the returned cursor sits right after the insertion
        #expect(text == "é👍 = newer;")
        _ = text.insert(dictated: " // end", at: nil)
        #expect(text == "é👍 = newer; // end")

        var short = "ab"
        _ = short.insert(dictated: "c", at: cursor)   // a cursor from longer text must not crash
        #expect(short == "abc")
    }
}
