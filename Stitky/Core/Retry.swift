import Foundation

/// Retries `op` up to `times` attempts with `delay` between them.
/// A disconnect is final and is not retried.
func retrying<T>(times: Int, delay: Duration, _ op: () async throws -> T) async throws -> T {
    var attempt = 1
    while true {
        do {
            return try await op()
        } catch PrintError.disconnected {
            throw PrintError.disconnected
        } catch {
            if attempt >= times { throw error }
            attempt += 1
            if delay > .zero { try await Task.sleep(for: delay) }
        }
    }
}
