import SwiftUI
import UserNotifications
import Firebase


import UIKit
import Firebase
import FirebaseMessaging
import UserNotifications

class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate, MessagingDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        FirebaseApp.configure()

        UNUserNotificationCenter.current().delegate = self
        application.registerForRemoteNotifications()
        Messaging.messaging().delegate = self

        return true
    }

    func messaging(_ messaging: Messaging, didReceiveRegistrationToken fcmToken: String?) {
        print("FCM token: \(String(describing: fcmToken))")
        // TODO: upload this token to Firestore under users/{uid}.fcmTokens
    }
}

@main
struct BeWheel2App: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    @StateObject private var store = ItemStore()

    @AppStorage("remindersEnabled")     private var remindersEnabled: Bool = true
    @AppStorage("remindStartHour")      private var remindStartHour: Int = 17
    @AppStorage("remindStartMinute")    private var remindStartMinute: Int = 0
    @AppStorage("remindEndHour")        private var remindEndHour: Int = 21
    @AppStorage("remindEndMinute")      private var remindEndMinute: Int = 0

    var body: some Scene {
        WindowGroup {
            LandingView()
                .environmentObject(store)
                .onAppear {
                    Task {
                        if remindersEnabled,
                           await NotificationManager.shared.requestAuthorizationIfNeeded() {
                            let start = remindStartHour * 60 + remindStartMinute       // minutes since midnight
                            let end   = remindEndHour   * 60 + remindEndMinute
                            await NotificationManager.shared.scheduleRandomDailyReminders(
                                startMinute: start, endMinute: end, daysAhead: 14
                            )
                        }
                    }
                }
        }
    }
}
