import AppKit
import UserNotifications

/// Root application delegate. Drives the two operating modes:
///
/// - **Post mode** (`CLIOptions` present): request auth, post/remove/list, then exit.
/// - **Callback mode** (`options == nil`): nihil was re-launched by the OS because the user
///   clicked a previously delivered notification. The `NotificationDelegate` handles the
///   response and exits when done.
@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    private let options: CLIOptions?
    private let notificationDelegate: NotificationDelegate

    public init(options: CLIOptions?) {
        self.options = options
        self.notificationDelegate = NotificationDelegate()
        super.init()
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        // Install the delegate before the run loop can fire any pending callbacks.
        UNUserNotificationCenter.current().delegate = notificationDelegate

        Task {
            if let options {
                await handleCLIOptions(options)
            }
            else {
                // Callback mode: the delegate will call NSApp.terminate() after handling.
                // Guard against the delegate never firing (e.g. permission revoked).
                try? await Task.sleep(for: .seconds(10))
                NSApp.terminate(nil)
            }
        }
    }

    // MARK: - CLI dispatch

    /// Route the parsed options to the appropriate subsystem, then exit.
    private func handleCLIOptions(_ options: CLIOptions) async {
        let poster = NotificationPoster()

        if let groupID = options.remove {
            await poster.remove(groupID: groupID)
            NSApp.terminate(nil)
            return
        }

        if let groupID = options.list {
            let notifications = await poster.list(groupID: groupID)
            printList(notifications)
            NSApp.terminate(nil)
            return
        }

        // Resolve message from --message or stdin.
        guard let message = options.message ?? readStdin() else {
            fputs("error: no message provided. Use --message or pipe via stdin.\n", stderr)
            NSApp.terminate(nil)
            return
        }

        do {
            try await poster.post(message: message, options: options)
        }
        catch NihilError.authorizationDenied {
            fputs(
                "error: notification permission denied.\n"
                    + "Grant access: System Settings → Notifications → nihil\n",
                stderr
            )
        }
        catch {
            fputs("error: \(error)\n", stderr)
        }

        NSApp.terminate(nil)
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
        for n in notifications {
            let c = n.request.content
            let group = c.userInfo[CallbackExecutor.UserInfoKey.group] as? String ?? ""
            print("\(group)\t\(c.title)\t\(c.subtitle)\t\(c.body)\t\(n.date)")
        }
    }
}
