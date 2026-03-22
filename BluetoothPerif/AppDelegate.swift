import UIKit

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        BLEPeripheralController.shared.start()
        return true
    }

    func applicationDidEnterBackground(_ application: UIApplication) {
        BLEPeripheralController.shared.handleDidEnterBackground()
    }

    func applicationWillEnterForeground(_ application: UIApplication) {
        BLEPeripheralController.shared.handleWillEnterForeground()
    }
}
