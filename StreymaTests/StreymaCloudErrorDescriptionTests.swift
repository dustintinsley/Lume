import Foundation
@testable import Streyma
import StreymaCloudKit
import Testing

struct StreymaCloudErrorDescriptionTests {
    private static let everyCase: [StreymaCloudError] = [
        .badRequest(message: "rid 7f3a rejected"),
        .badAuth,
        .deviceRevoked,
        .signupClosed,
        .accountDeleted,
        .notFound,
        .accountExists,
        .pairingAlreadySealed,
        .resyncRequired,
        .recordTooLarge,
        .rateLimited(retryAfter: 30),
        .quotaExceeded,
        .server(status: 503, code: "unavailable"),
        .transport(URLError(.timedOut)),
        .decoding("missing key seq at changes.0"),
        .missingCredentials
    ]

    @Test func `every case has a sentence and a log detail`() {
        for error in Self.everyCase {
            #expect(!StreymaCloudErrorDescription.message(for: error).isEmpty, "\(error)")
            #expect(!StreymaCloudErrorDescription.logDetail(for: error).isEmpty, "\(error)")
        }
    }

    @Test func `account errors read as their own sentence, not the generic fallback`() {
        let errors: [StreymaCloudAccountError] = [
            .unavailable, .notJoined, .alreadyJoined, .keychainUnavailable, .invalidPairingCode, .pairingExpired,
            .pairingFailed, .serverMismatch, .cannotRevokeCurrentDevice, .invalidRecoveryKey, .recoveryKeyTypo,
            .wrongRecoveryKey
        ]
        let fallback = LogRedaction.scrubURLs(in: (StreymaCloudAccountError.pairingExpired as any Error).localizedDescription)
        for error in errors {
            let message = StreymaCloudErrorDescription.message(for: error as any Error)
            #expect(!message.isEmpty && message != fallback, "\(error)")
        }
        #expect(StreymaCloudErrorDescription.message(for: StreymaCloudAccountError.pairingExpired as any Error)
            == StreymaCloudErrorDescription.message(for: StreymaCloudError.notFound))
    }

    @Test func `states shared with the status row read the same`() {
        #expect(StreymaCloudErrorDescription.message(for: .quotaExceeded) == "Streyma Cloud storage is full. New changes stay on this device.")
        #expect(StreymaCloudErrorDescription.message(for: .rateLimited(retryAfter: nil)) == "Streyma Cloud is busy. Sync will retry automatically.")
        #expect(StreymaCloudErrorDescription.message(for: .transport(URLError(.notConnectedToInternet)))
            == "Streyma Cloud can’t be reached. Sync resumes automatically.")
    }

    @Test func `an existing account points to joining instead`() {
        let message = "This account already exists. Join with a code or your recovery key instead."
        #expect(StreymaCloudErrorDescription.message(for: .accountExists) == message)
        #expect(StreymaCloudErrorDescription.actionMessage(for: StreymaCloudError.accountExists) == message)
        #expect(StreymaCloudErrorDescription.logDetail(for: .accountExists) == "accountExists")
    }

    @Test func `one-off actions ask to try again instead of promising a retry`() {
        let tryAgain = "Streyma Cloud can’t be reached right now. Try again in a moment."
        #expect(StreymaCloudErrorDescription.actionMessage(for: StreymaCloudError.transport(URLError(.notConnectedToInternet))) == tryAgain)
        #expect(StreymaCloudErrorDescription.actionMessage(for: StreymaCloudError.server(status: 503, code: "unavailable")) == tryAgain)
        #expect(StreymaCloudErrorDescription.actionMessage(for: StreymaCloudError.rateLimited(retryAfter: 5))
            == "Streyma Cloud is busy. Try again in a moment.")
        #expect(StreymaCloudErrorDescription.actionMessage(for: StreymaCloudError.signupClosed)
            == StreymaCloudErrorDescription.message(for: .signupClosed))
        #expect(StreymaCloudErrorDescription.actionMessage(for: StreymaCloudAccountError.notJoined)
            == StreymaCloudErrorDescription.message(for: StreymaCloudAccountError.notJoined))
    }

    @Test func `the server's free text never reaches either rendering`() {
        let error = StreymaCloudError.badRequest(message: "rid 7f3a rejected for acct_fictional01")
        #expect(!StreymaCloudErrorDescription.message(for: error).contains("acct_fictional01"))
        #expect(StreymaCloudErrorDescription.logDetail(for: error) == "badRequest")
    }

    @Test func `log detail names status, code and retry delay`() {
        #expect(StreymaCloudErrorDescription.logDetail(for: .server(status: 503, code: "unavailable"))
            == "server(status: 503, code: unavailable)")
        #expect(StreymaCloudErrorDescription.logDetail(for: .server(status: 502, code: nil)) == "server(status: 502, code: none)")
        #expect(StreymaCloudErrorDescription.logDetail(for: .rateLimited(retryAfter: 1.2)) == "rateLimited(retryAfter: 2s)")
        #expect(StreymaCloudErrorDescription.logDetail(for: .transport(URLError(.timedOut))) == "transport(NSURLErrorDomain -1001)")
        #expect(StreymaCloudErrorDescription.logDetail(for: .deviceRevoked) == "deviceRevoked")
        #expect(StreymaCloudErrorDescription.logDetail(for: .pairingAlreadySealed) == "pairingAlreadySealed")
    }

    @Test func `an unexpected server code is reduced to identifier characters`() {
        let detail = StreymaCloudErrorDescription.logDetail(for: .server(status: 500, code: "oops Bearer abc.def https://x.test/"))
        #expect(detail == "server(status: 500, code: oopsBearerabcdefhttpsxtest)")
    }

    @Test func `other errors fall back to a redacted rendering`() {
        let error = NSError(domain: "TestDomain", code: 3, userInfo: [NSLocalizedDescriptionKey: "failed at https://cloud.example.test/v1/x"])
        #expect(StreymaCloudErrorDescription.message(for: error) == "failed at https://<redacted>")
        #expect(StreymaCloudErrorDescription.logDetail(for: error) == "TestDomain 3: failed at https://<redacted>")
    }

    @Test func `server kind names the build's server without its address`() throws {
        #expect(StreymaCloudConfig.serverKind(for: StreymaCloudConfig.streymaURL) == .official)
        #expect(StreymaCloudConfig.serverKind(for: StreymaCloudAPI.stagingURL) == .staging)
        #expect(try StreymaCloudConfig.serverKind(for: #require(URL(string: "https://cloud.streamen.app/"))) == .official)
        #expect(StreymaCloudConfig.serverKind(for: StreymaCloudAPI.officialURL) == .official)
        // The pre-rename addresses are the same servers.
        #expect(StreymaCloudConfig.comparable(StreymaCloudAPI.legacyOfficialURL) == StreymaCloudConfig.comparable(StreymaCloudAPI.officialURL))
        #expect(StreymaCloudConfig.comparable(StreymaCloudAPI.legacyStagingURL) == StreymaCloudConfig.comparable(StreymaCloudAPI.stagingURL))
        #expect(StreymaCloudConfig.serverKind(for: StreymaCloudAPI.legacyStagingURL) == .staging)
        #expect(try StreymaCloudConfig.serverKind(for: #require(URL(string: "https://sync.example.test"))) == .custom)
    }
}
