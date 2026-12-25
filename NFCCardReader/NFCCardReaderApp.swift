import SwiftUI

@main
struct NFCCardReaderApp: App {
    @StateObject private var reader = NFCReader()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(reader)
                .onOpenURL { url in
                    if url.scheme == "nfcreader" {
                        reader.begin()
                    }
                }
        }
    }
}