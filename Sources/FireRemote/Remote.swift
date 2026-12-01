import AppKit
import ServiceManagement
import os

/// What the window shows, and what keyboard and mouse do to the stick.
@MainActor
final class Remote: ObservableObject {
    enum Status: Equatable {
        case connecting
        case ready
        case unpaired
        case awaitingPin
        case failed(String)
    }

    @Published private(set) var status = Status.connecting {
        didSet { log.info("status: \(String(describing: self.status), privacy: .public)") }
    }
    /// Something the stick refused, shown until it next agrees.
    @Published private(set) var complaint: String?
    @Published private(set) var held: Key?
    @Published private(set) var apps: [TVApp] = []
    @Published var typing = false
    @Published var host: String {
        didSet {
            guard host != oldValue else { return }
            UserDefaults.standard.set(host, forKey: "host")
            stick.host = host
            apps = []
            refresh()
        }
    }
    @Published var startsAtLogin: Bool {
        didSet { setStartsAtLogin() }
    }

    private typealias Job = @MainActor () async -> Void

    private let stick: Stick
    private let jobs: AsyncStream<Job>.Continuation
    private let log = Logger(subsystem: "local.FireRemote", category: "remote")

    init() {
        let defaults = UserDefaults.standard
        let host = defaults.string(forKey: "host") ?? "192.168.1.162"
        self.host = host
        stick = Stick(host: host, token: defaults.string(forKey: "token"))
        startsAtLogin = SMAppService.mainApp.status == .enabled

        // Calls go to the stick one at a time, in the order they were made:
        // a button must not come up before it has gone down.
        let (stream, jobs) = AsyncStream.makeStream(of: Job.self)
        self.jobs = jobs
        Task { for await job in stream { await job() } }

        NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) == true } ? nil : event
        }
        let windows = NotificationCenter.default
        windows.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        windows.addObserver(forName: NSWindow.didResignKeyNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.letGo()
                self?.typing = false
            }
        }

        if !defaults.bool(forKey: "loginChosen") {
            defaults.set(true, forKey: "loginChosen")
            startsAtLogin = true
            setStartsAtLogin()
        }
        refresh()
    }

    // MARK: - Buttons

    func press(_ key: Key) {
        held = key
        guard status == .ready else {
            if case .failed = status { refresh() }
            return
        }
        switch key.touch {
        case .held:
            send(Wire.key(key, .down))
        case .once:
            send(Wire.key(key, nil))
        case .repeated:
            jobs.yield {
                repeat { await self.call(Wire.key(key, nil)) } while self.held == key && self.status == .ready
            }
        }
    }

    func release(_ key: Key) {
        guard held == key else { return }
        held = nil
        if key.touch == .held { send(Wire.key(key, .up)) }
    }

    private func letGo() {
        if let held { release(held) }
    }

    func type(_ text: String) {
        typing = false
        if !text.isEmpty { send(Wire.text(text)) }
    }

    func launch(_ app: TVApp) {
        send(Wire.launch(app))
    }

    // MARK: - Getting and staying connected

    /// Finds out where we stand with the stick.
    func refresh() {
        guard status != .awaitingPin else { return }
        if status != .ready { status = .connecting }
        jobs.yield { await self.check() }
    }

    private func check() async {
        guard await call(Wire.status) != nil else { return }
        status = .ready
        if apps.isEmpty, let listed = await call(Wire.apps) {
            apps = Wire.apps(from: listed)
        }
    }

    /// Asks the stick to show a PIN on the TV.
    func pair() {
        jobs.yield {
            if await self.call(Wire.showPin) != nil { self.status = .awaitingPin }
        }
    }

    func enter(pin: String) {
        jobs.yield {
            guard let answer = await self.call(Wire.verify(pin: pin)) else { return }
            guard let token = Wire.token(from: answer) else {
                self.status = .unpaired
                self.complaint = "That was not the PIN"
                return
            }
            self.stick.token = token
            UserDefaults.standard.set(token, forKey: "token")
            await self.check()
        }
    }

    private func send(_ call: Wire.Call) {
        jobs.yield { await self.call(call) }
    }

    /// Makes one call. Nil, with the status saying why, if it did not go through.
    @discardableResult
    private func call(_ call: Wire.Call) async -> Data? {
        do {
            let answer = try await stick.send(call)
            complaint = nil
            return answer
        } catch Stick.Problem.unpaired {
            status = .unpaired
        } catch Stick.Problem.refused(let why) {
            complaint = why
        } catch {
            status = .failed("No answer from \(host)")
        }
        return nil
    }

    // MARK: - Starting at login

    private func setStartsAtLogin() {
        let item = SMAppService.mainApp
        do {
            if startsAtLogin {
                if item.status != .enabled { try item.register() }
            } else if item.status == .enabled {
                try item.unregister()
            }
        } catch {
            complaint = error.localizedDescription
        }
        log.info("starts at login: \(item.status == .enabled, privacy: .public)")
    }

    // MARK: - The keyboard

    /// True when the key was the remote's and should go no further.
    private func handle(_ event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection([.command, .control, .option]).isEmpty else { return false }

        if event.window?.firstResponder is NSTextView {
            // Typing into a field: every key is the field's, bar escape, which leaves it.
            guard event.type == .keyDown, event.keyCode == 53 else { return false }
            typing = false
            event.window?.makeFirstResponder(nil)
            return true
        }
        if event.type == .keyDown, event.charactersIgnoringModifiers == "/" {
            typing = status == .ready
            return true
        }
        guard let key = Key(event: event) else { return false }
        if event.type == .keyUp {
            release(key)
        } else if !event.isARepeat {
            press(key)
        }
        return true
    }
}
