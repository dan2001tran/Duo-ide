import Foundation
import Testing
@testable import DuoIDE

private final class Token {}

private func fixture<T: Decodable>(_ name: String, as: T.Type = T.self) throws -> T {
    let url = try #require(Bundle(for: Token.self).url(forResource: name, withExtension: "json"))
    return try GitHubClient.decoder.decode(T.self, from: Data(contentsOf: url))
}

struct ModelDecodingTests {
    @Test func repos() throws {
        let repo = try #require(try fixture("repos", as: [Repo].self).first)
        #expect(repo.fullName == "octocat/Hello-World")
        #expect(repo.defaultBranch == "main")
    }

    @Test func branches() throws {
        #expect(try fixture("branches", as: [Branch].self).map(\.name) == ["main", "agent/fix-login"])
    }

    @Test func tree() throws {
        let tree = try fixture("tree", as: Tree.self)
        #expect(!tree.truncated)
        #expect(tree.tree.map(\.type) == ["blob", "tree", "blob"])
        #expect(tree.tree[1].size == nil)
    }

    @Test func contentsDecodesWrappedBase64() throws {
        let file = try fixture("contents", as: FileContent.self)
        #expect(file.text == "print(\"hello\")\n")
        #expect(file.sha == "7c258a9869f33c1e1e1f74fbb32f07c86cb5a75b")
    }

    @Test func compare() throws {
        let files = try #require(try fixture("compare", as: Comparison.self).files)
        #expect(files[0].patch?.hasPrefix("@@ -1 +1 @@") == true)
        #expect(files[0].additions == 1 && files[0].deletions == 1)
        #expect(files[1].previousFilename == "Sources/Auth.swift")
        #expect(files[1].patch == nil)
    }

    @Test func update() throws {
        let result = try fixture("update", as: CommitResult.self)
        #expect(result.content.sha == "95b966ae1c166bd92f8ae7d1c313e738c731dfc3")
        #expect(result.commit.sha == "7638417db6d59f3c431d3e1f261cc637155684cd")
    }

    @Test func token() throws {
        #expect(try fixture("token", as: TokenResponse.self).accessToken == "gho_16C7e42F292c6912E7710c838347Ae178B4a")
    }
}

struct GitHubAuthTests {
    let auth = GitHubAuth(clientID: "abc123", clientSecret: "s", state: "the-state", verifier: "dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk")

    @Test func authorizeURL() throws {
        let items = try #require(URLComponents(url: auth.authorizeURL, resolvingAgainstBaseURL: false)?.queryItems)
        let query = Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") })
        #expect(auth.authorizeURL.absoluteString.hasPrefix("https://github.com/login/oauth/authorize?"))
        #expect(query == [
            "client_id": "abc123",
            "redirect_uri": "duoide://oauth",
            "scope": "repo",
            "state": "the-state",
            // RFC 7636 appendix B test vector
            "code_challenge": "E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM",
            "code_challenge_method": "S256",
        ])
    }

    @Test func randomStringIsAValidVerifier() {
        let s = GitHubAuth.randomString()
        #expect(s.count == 43)
        #expect(s.allSatisfy { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" })
        #expect(s != GitHubAuth.randomString())
    }

    @Test func callbackReturnsCode() throws {
        #expect(try auth.code(from: URL(string: "duoide://oauth?code=xyz&state=the-state")!) == "xyz")
    }

    @Test func callbackRejectsWrongState() {
        #expect(throws: AuthError.stateMismatch) {
            try auth.code(from: URL(string: "duoide://oauth?code=xyz&state=evil")!)
        }
    }

    @Test func callbackSurfacesGitHubError() {
        #expect(throws: AuthError.github("The user has denied your application access.")) {
            try auth.code(from: URL(string: "duoide://oauth?error=access_denied&error_description=The+user+has+denied+your+application+access.&state=the-state")!)
        }
    }
}
