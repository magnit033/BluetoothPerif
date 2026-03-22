import SwiftUI

@main
struct BluetoothPerifApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var bleController = BLEPeripheralController.shared

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(bleController)
        }
    }
}
