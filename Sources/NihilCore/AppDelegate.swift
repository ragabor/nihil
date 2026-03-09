import AppKit
import UserNotifications

/// Root application delegate. Drives the two operating modes:
///
/// - **CLI mode** (`NihilMode` present): request auth, post/remove/list, then exit.
/// - **Callback mode** (`mode == nil`): nihil was re-launched by the OS because the user
///   clicked a previously delivered notification. The `NotificationDelegate` handles the
///   response and exits when done.
@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    private let mode: NihilMode?
    private let notificationDelegate: NotificationDelegate

    public init(mode: NihilMode?) {
        self.mode = mode
        self.notificationDelegate = NotificationDelegate()
        super.init()
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        // Install the delegate before the run loop can fire any pending callbacks.
        UNUserNotificationCenter.current().delegate = notificationDelegate

        Task {
            if let mode {
                await handleMode(mode)
            } else {
                // Callback mode: the delegate will call NSApp.terminate() after handling.
                // Guard against the delegate never firing (e.g. permission revoked).
                try? await Task.sleep(for: .seconds(10))
                NSApp.terminate(nil)
            }
        }
    }

    // MARK: - CLI dispatch

    /// Route the parsed mode to the appropriate subsystem, then exit.
    private func handleMode(_ mode: NihilMode) async {
        let poster = NotificationPoster()

        switch mode {
        case .remove(let groupID):
            await poster.remove(groupID: groupID)
            NSApp.terminate(nil)

        case .list(let groupID):
            let notifications = await poster.list(groupID: groupID)
            printList(notifications)
            NSApp.terminate(nil)

        case .post(let opts):
            guard let message = opts.message ?? readStdin() else {
                fputs("error: no message provided. Use --message or pipe via stdin.\n", stderr)
                NSApp.terminate(nil)
                return
            }
            do {
                try await poster.post(message: message, options: opts)
            } catch NihilError.authorizationDenied {
                fputs(
                    "error: notification permission denied.\n"
                        + "Grant access: System Settings → Notifications → nihil\n",
                    stderr
                )
            } catch {
                fputs("error: \(error)\n", stderr)
            }
            NSApp.terminate(nil)
        }
    }

    // MARK: - Helpers

    private func readStdin() -> String? {
        guard isatty(STDIN_FILENO) == 0 else { return nil }
        let data = FileHandle.standardInput.readDataToEndOfFile()
        let raw = String(data: data, encoding: .utf8) ?? ""
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func printList(_ notifications: [UNNotification]) {
        print("GroupID\tTitle\tSubtitle\tMessage\tDelivered At")
        for notification in notifications {
            let content = notification.request.content
            let group = content.userInfo[CallbackExecutor.UserInfoKey.group] as? String ?? ""
            print("\(group)\t\(content.title)\t\(content.subtitle)\t\(content.body)\t\(notification.date)")
        }
    }
}
