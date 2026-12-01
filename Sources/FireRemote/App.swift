import SwiftUI

@main
struct FireRemoteApp: App {
    @StateObject private var remote = Remote()

    var body: some Scene {
        MenuBarExtra("Fire TV Remote", systemImage: "av.remote") {
            RemoteView(remote: remote)
        }
        .menuBarExtraStyle(.window)
    }
}
