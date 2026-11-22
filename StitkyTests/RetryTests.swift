import XCTest
@testable import Stitky

final class RetryTests: XCTestCase {
    func testSucceedsAfterFailures() async throws {
        var attempts = 0
        let value = try await retrying(times: 3, delay: .zero) { () async throws -> Int in
            attempts += 1
            if attempts < 3 { throw PrintError.timeout }
            return 42
        }
        XCTAssertEqual(value, 42)
        XCTAssertEqual(attempts, 3)
    }

    func testGivesUpAfterLimit() async {
        var attempts = 0
        do {
            _ = try await retrying(times: 3, delay: .zero) { () async throws -> Int in
                attempts += 1
                throw PrintError.timeout
            }
            XCTFail("expected throw")
        } catch {
            XCTAssertEqual(error as? PrintError, .timeout)
        }
        XCTAssertEqual(attempts, 3)
    }

    func testDoesNotRetryDisconnected() async {
        var attempts = 0
        _ = try? await retrying(times: 3, delay: .zero) { () async throws -> Int in
            attempts += 1
            throw PrintError.disconnected
        }
        XCTAssertEqual(attempts, 1)
    }
}
