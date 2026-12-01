import Foundation

/// What is said to the stick and what it says back, kept apart from deciding
/// what to say. The service is the one Amazon's phone app talks to: JSON over
/// HTTPS on port 8080, which nobody has documented.
enum Wire {
    struct Call {
        var method = "POST"
        var path: String
        var body: [String: Any]?
    }

    enum Motion: String {
        case down = "keyDown"
        case up = "keyUp"
    }

    // MARK: - Calls

    static let status = Call(method: "GET", path: "/v1/FireTV/status")
    static let apps = Call(method: "GET", path: "/v1/FireTV/apps")
    static let showPin = Call(path: "/v1/FireTV/pin/display", body: ["friendlyName": "Laptop remote"])

    static func verify(pin: String) -> Call {
        Call(path: "/v1/FireTV/pin/verify", body: ["pin": pin])
    }

    static func text(_ text: String) -> Call {
        Call(path: "/v1/FireTV/text", body: ["text": text])
    }

    static func launch(_ app: TVApp) -> Call {
        let id = app.id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? app.id
        return Call(path: "/v1/FireTV/app/\(id)")
    }

    /// A button going down or up, or with no motion the whole press at once.
    static func key(_ key: Key, _ motion: Motion?) -> Call {
        switch key {
        case .up: button("dpad_up", motion)
        case .down: button("dpad_down", motion)
        case .left: button("dpad_left", motion)
        case .right: button("dpad_right", motion)
        case .select: button("select", motion)
        case .back: button("back", motion)
        case .home: button("home", motion)
        case .menu: button("menu", motion)
        case .rewind: media("scan", direction: "back", motion)
        case .playPause: media("play", direction: nil, motion)
        case .fastForward: media("scan", direction: "forward", motion)
        case .volumeDown: button("volume_down", motion)
        case .mute: button("mute", motion)
        case .volumeUp: button("volume_up", motion)
        case .guide: button("epg", motion)
        case .power: button("power", motion)
        }
    }

    private static func button(_ action: String, _ motion: Motion?) -> Call {
        Call(path: "/v1/FireTV?action=\(action)", body: motion.map { ["keyActionType": $0.rawValue] })
    }

    /// The media buttons say the same thing as the others, one level down.
    private static func media(_ action: String, direction: String?, _ motion: Motion?) -> Call {
        var body: [String: Any] = [:]
        body["direction"] = direction
        body["keyAction"] = motion.map { ["keyActionType": $0.rawValue] }
        return Call(path: "/v1/media?action=\(action)", body: body.isEmpty ? nil : body)
    }

    // MARK: - Requests

    static func request(_ call: Call, host: String, token: String?) -> URLRequest? {
        guard let url = URL(string: "https://\(host):8080\(call.path)") else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = call.method
        request.setValue("0987654321", forHTTPHeaderField: "x-api-key")  // the same for every stick
        request.setValue(token, forHTTPHeaderField: "x-client-token")
        if let body = call.body {
            request.setValue("application/json", forHTTPHeaderField: "content-type")
            request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        }
        return request
    }

    /// The service sleeps when nobody has used it for a while. This asks for
    /// it by name, on another port, which wakes it.
    static func start(host: String) -> URLRequest? {
        guard let url = URL(string: "http://\(host):8009/apps/FireTVRemote") else { return nil }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        return request
    }

    // MARK: - Answers

    private struct Said: Decodable {
        let description: String
    }

    private struct Listed: Decodable {
        let appId: String
        let name: String
        let isInstalled: Bool
    }

    /// The token a right PIN earns. A wrong one earns an empty answer.
    static func token(from data: Data) -> String? {
        let token = (try? JSONDecoder().decode(Said.self, from: data))?.description ?? ""
        return token.isEmpty ? nil : token
    }

    static func complaint(in data: Data) -> String {
        (try? JSONDecoder().decode(Said.self, from: data))?.description ?? "The stick refused"
    }

    static func apps(from data: Data) -> [TVApp] {
        let listed = (try? JSONDecoder().decode([Listed].self, from: data)) ?? []
        return listed.filter(\.isInstalled).map { TVApp(id: $0.appId, name: $0.name) }
    }
}
