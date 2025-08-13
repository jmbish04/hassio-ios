import SwiftUI
import FirebaseCore
import FirebaseMessaging

// This class handles the app lifecycle events for setting up push notifications.
// To use it, add the following property wrapper to your main App struct:
// @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
class AppDelegate: NSObject, UIApplicationDelegate, MessagingDelegate {

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        // Configure Firebase
        FirebaseApp.configure()

        // Register for remote notifications
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound]) { granted, error in
            if let error = error {
                print("Error requesting notification authorization: \(error.localizedDescription)")
            }
        }
        UIApplication.shared.registerForRemoteNotifications()

        // Set the messaging delegate
        Messaging.messaging().delegate = self

        return true
    }

    // This method is called when a new FCM token is generated.
    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        guard let token = fcmToken else {
            print("FCM token is nil")
            return
        }

        print("FCM registration token: \(token)")

        // Send the token to your backend server.
        Task {
            let api = APIClient(baseURL: SecureStore.get("baseURL"), apiKey: SecureStore.get("apiKey"))
            do {
                try await api.registerDevice(token: token)
                print("Successfully registered device token with backend.")
            } catch {
                print("Error registering device token with backend: \(error.localizedDescription)")
            }
        }
    }
}
