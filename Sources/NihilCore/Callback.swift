import AppKit
import Foundation
import UserNotifications

// MARK: - Protocols (dependency injection seams for unit tests)

/// Abstraction over `NSWorkspace` for opening URLs and looking up applications.
public protocol WorkspaceInterface {
    @discardableResult
    func open(_ url: URL) -> Bool
    func urlForApplication(withBundleIdentifier bundleID: String) -> URL?
}

/// Abstraction over `Process` for executing shell commands.
public protocol CommandRunnerInterface {
    @discardableResult
    func run(command: String) -> Int32
}

// MARK: - System implementations

public struct SystemWorkspace: WorkspaceInterface {
    public init() {}

    @discardableResult
    public func open(_ url: URL) -> Bool {
        NSWorkspace.shared.open(url)
    }

    public func urlForApplication(withBundleIdentifier bundleID: String) -> URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
    }
}

public struct SystemCommandRunner: CommandRunnerInterface {
    public init() {}

    @discardableResult
    public func run(command: String) -> Int32 {
        let process = Process()
        process.launchPath = "/bin/sh"
        process.arguments = ["-c", command]
        process.launch()
        process.waitUntilExit()
        return process.terminationStatus
    }
}

// MARK: - CallbackExecutor

/// Dispatches post-click actions encoded in a notification's `userInfo` dictionary.
///
/// Actions are stored under well-known keys (see `UserInfoKey`) when a notification
/// is posted, and read back here when the user clicks the notification body or a button.
public struct CallbackExecutor {
    /// Keys used to store callback data in `UNNotificationContent.userInfo`.
    public enum UserInfoKey {
        public static let execute = "nihil.execute"
        public static let open = "nihil.open"
        public static let activate = "nihil.activate"
        public static let group = "nihil.group"
        public static let actionPrefix = "nihil.action."
        public static let actionTypeSuffix = ".type"
    }

    private let workspace: WorkspaceInterface
    private let runner: CommandRunnerInterface

    public init(
        workspace: WorkspaceInterface = SystemWorkspace(),
        runner: CommandRunnerInterface = SystemCommandRunner()
    ) {
        self.workspace = workspace
        self.runner = runner
    }

    /// Execute the callbacks stored in a notification's `userInfo`.
    ///
    /// - Parameter userInfo: The `userInfo` from a `UNNotificationResponse`.
    ///   May contain `execute`, `open`, and/or `activate` keys (body click), or
    ///   per-button `nihil.action.<id>` / `nihil.action.<id>.type` keys (button click).
    /// - Parameter actionIdentifier: The identifier of the button the user pressed,
    ///   `UNNotificationDefaultActionIdentifier` if the body was clicked, or `nil`.
    public func execute(userInfo: [AnyHashable: Any], actionIdentifier: String? = nil) {
        // Dismiss — no dispatch.
        if actionIdentifier == UNNotificationDismissActionIdentifier {
            return
        }

        let isBodyClick =
            actionIdentifier == nil
            || actionIdentifier == UNNotificationDefaultActionIdentifier

        if !isBodyClick, let actionID = actionIdentifier {
            dispatchButtonAction(id: actionID, userInfo: userInfo)
        } else {
            dispatchBodyCallbacks(userInfo: userInfo)
        }
    }

    // MARK: - Private dispatch helpers

    private func dispatchButtonAction(id: String, userInfo: [AnyHashable: Any]) {
        let valueKey = UserInfoKey.actionPrefix + id
        let typeKey = valueKey + UserInfoKey.actionTypeSuffix
        guard
            let value = userInfo[valueKey] as? String,
            let typeString = userInfo[typeKey] as? String
        else { return }

        switch NotificationAction.ActionType(rawValue: typeString) {
        case .execute:
            runner.run(command: value)
        case .open:
            openURL(value)
        case .activate:
            activateApp(value)
        case .none:
            break
        }
    }

    private func dispatchBodyCallbacks(userInfo: [AnyHashable: Any]) {
        if let command = userInfo[UserInfoKey.execute] as? String {
            runner.run(command: command)
        }
        if let urlString = userInfo[UserInfoKey.open] as? String {
            openURL(urlString)
        }
        if let bundleID = userInfo[UserInfoKey.activate] as? String {
            activateApp(bundleID)
        }
    }

    private func openURL(_ urlString: String) {
        if let url = URL(string: urlString) {
            workspace.open(url)
        } else {
            fputs("nihil: invalid URL: \(urlString)\n", stderr)
        }
    }

    private func activateApp(_ bundleID: String) {
        if let appURL = workspace.urlForApplication(withBundleIdentifier: bundleID) {
            workspace.open(appURL)
        } else {
            fputs("nihil: app not found: \(bundleID)\n", stderr)
        }
    }
}
