import SwiftUI

struct RemoteView: View {
    @ObservedObject var remote: Remote
    @State private var text = ""
    @State private var pin = ""
    @State private var address = ""
    @State private var showingSettings = false
    @FocusState private var fieldFocused: Bool

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 6) {
                face(.guide)
                appsMenu
                face(.power)
            }
            VStack(spacing: 6) {
                face(.up)
                row(.left, .select, .right)
                face(.down)
            }
            VStack(spacing: 6) {
                row(.back, .home, .menu)
                row(.rewind, .playPause, .fastForward)
                row(.volumeDown, .mute, .volumeUp)
            }
            entry
            Divider()
            footer
        }
        .padding(14)
        .frame(width: 220)
    }

    private func row(_ keys: Key...) -> some View {
        HStack(spacing: 6) {
            ForEach(keys, id: \.self) { face($0) }
        }
    }

    /// A button that is held for as long as the mouse is, as on the remote.
    private func face(_ key: Key) -> some View {
        Button {} label: {
            Image(systemName: key.symbol)
        }
        .buttonStyle(Face(lit: remote.held == key) { down in
            if down { remote.press(key) } else { remote.release(key) }
        })
        .help(key.hint)
    }

    private var appsMenu: some View {
        Menu {
            ForEach(remote.apps) { app in
                Button(app.name) { remote.launch(app) }
            }
        } label: {
            Image(systemName: "square.grid.2x2.fill")
                .font(.system(size: 15, weight: .medium))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .frame(width: 60, height: 40)
        .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 9))
        .disabled(remote.apps.isEmpty)
        .help("Apps")
    }

    /// The line under the buttons: text to send, or whatever pairing needs next.
    @ViewBuilder private var entry: some View {
        switch remote.status {
        case .unpaired:
            Button(action: remote.pair) {
                Label("Pair with the stick", systemImage: "link")
                    .frame(maxWidth: .infinity)
            }
            .help("Shows a PIN on the TV")
        case .awaitingPin:
            field("PIN shown on the TV", text: $pin) {
                remote.enter(pin: pin.trimmingCharacters(in: .whitespaces))
                pin = ""
            }
        default:
            if remote.typing {
                field("Text to send, then return", text: $text) {
                    remote.type(text)
                    text = ""
                }
            } else {
                Button {
                    remote.typing = true
                } label: {
                    Label("Type text", systemImage: "keyboard")
                        .frame(maxWidth: .infinity)
                }
                .disabled(remote.status != .ready)
                .help("Type into a search box on the TV (/)")
            }
        }
    }

    /// A field that takes the keyboard as soon as it appears.
    private func field(_ prompt: String, text: Binding<String>, submit: @escaping () -> Void) -> some View {
        TextField(prompt, text: text)
            .textFieldStyle(.roundedBorder)
            .focused($fieldFocused)
            .onAppear { DispatchQueue.main.async { fieldFocused = true } }
            .onSubmit(submit)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Button(action: remote.refresh) {
                    HStack(alignment: .firstTextBaseline, spacing: 6) {
                        Circle().fill(statusColour).frame(width: 7, height: 7)
                        Text(statusText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .buttonStyle(.plain)
                .help("Check the connection")
                Spacer()
                Button {
                    address = remote.host
                    showingSettings.toggle()
                } label: {
                    Image(systemName: "gearshape")
                }
                .buttonStyle(.borderless)
                .help("Settings")
                Button {
                    NSApp.terminate(nil)
                } label: {
                    Image(systemName: "xmark.circle")
                }
                .buttonStyle(.borderless)
                .help("Quit")
            }
            if showingSettings {
                TextField("Stick's IP address", text: $address)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { remote.host = address.trimmingCharacters(in: .whitespaces) }
                Toggle("Start at login", isOn: $remote.startsAtLogin)
                    .font(.caption)
            }
        }
    }

    private var statusText: String {
        switch remote.status {
        case .connecting: "Connecting to \(remote.host)…"
        case .ready: remote.complaint ?? "Connected"
        case .unpaired: remote.complaint ?? "Not paired"
        case .awaitingPin: "Waiting for the PIN"
        case .failed(let why): why
        }
    }

    private var statusColour: Color {
        switch remote.status {
        case .ready: remote.complaint == nil ? .green : .orange
        case .connecting, .unpaired, .awaitingPin: .orange
        case .failed: .red
        }
    }
}

private struct Face: ButtonStyle {
    let lit: Bool
    let held: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .medium))
            .frame(width: 60, height: 40)
            .background(Color.primary.opacity(lit ? 0.28 : 0.08), in: RoundedRectangle(cornerRadius: 9))
            .contentShape(RoundedRectangle(cornerRadius: 9))
            .onChange(of: configuration.isPressed) { _, down in held(down) }
    }
}
