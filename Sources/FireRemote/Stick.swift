import Foundation

/// The stick, as something calls are sent to.
@MainActor
final class Stick {
    enum Problem: Error {
        case unpaired         // it does not know us, or no longer does
        case refused(String)  // it heard, and said no
        case silent           // no answer at all
    }

    var host: String
    var token: String?

    private let session: URLSession

    init(host: String, token: String?) {
        self.host = host
        self.token = token
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 4
        session = URLSession(configuration: configuration, delegate: TakesItsWord(), delegateQueue: nil)
    }

    @discardableResult
    func send(_ call: Wire.Call) async throws -> Data {
        do {
            do {
                return try await attempt(call)
            } catch is URLError {
                try await start()
                return try await attempt(call)
            }
        } catch is URLError {
            throw Problem.silent
        }
    }

    private func attempt(_ call: Wire.Call) async throws -> Data {
        guard let request = Wire.request(call, host: host, token: token) else { throw Problem.silent }
        let (data, response) = try await session.data(for: request)
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return data
        case 401, 403: throw Problem.unpaired
        default: throw Problem.refused(Wire.complaint(in: data))
        }
    }

    /// Wakes the service and waits until it is listening.
    private func start() async throws {
        guard let request = Wire.start(host: host) else { throw Problem.silent }
        _ = try await session.data(for: request)
        for _ in 1...10 {
            try await Task.sleep(for: .milliseconds(300))
            do { _ = try await attempt(Wire.status) } catch is URLError { continue } catch {}
            return
        }
    }
}

/// The stick signs its own certificate, so there is nothing to check it
/// against. The session this serves talks to the stick and to nothing else.
private final class TakesItsWord: NSObject, URLSessionDelegate {
    func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        if let trust = challenge.protectionSpace.serverTrust {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.performDefaultHandling, nil)
        }
    }
}
