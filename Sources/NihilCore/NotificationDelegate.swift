import AppKit
import UserNotifications

/// `UNUserNotificationCenterDelegate` that handles two scenarios:
///
/// 1. **willPresent**: The notification arrives while nihil is frontmost (rare for a CLI tool,
///    but the OS requires the delegate to opt in to presenting it anyway).
///
/// 2. **didReceive**: The user clicked the notification body or a button.
///    Extracts callback data from `userInfo`, delegates to `CallbackExecutor`, then exits.
///
/// Both methods must be `nonisolated` because `UNUserNotificationCenter` calls them on
/// an arbitrary queue, not the main actor.
public final class NotificationDelegate: NSObject, UNUserNotificationCenterDelegate {
    private let executor: CallbackExecutor

    public init(executor: CallbackExecutor = CallbackExecutor()) {
        self.executor = executor
        super.init()
    }

    public nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }

    public nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        let actionIdentifier = response.actionIdentifier

        executor.execute(userInfo: userInfo, actionIdentifier: actionIdentifier)
        completionHandler()

        DispatchQueue.main.async {
            NSApp.terminate(nil)
        }
    }
}
