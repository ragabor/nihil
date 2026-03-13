import AppKit
import Foundation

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
    ///   May contain `execute`, `open`, and/or `activate` keys.
    /// - Parameter actionIdentifier: The identifier of the button the user pressed,
    ///   or `UNNotificationDefaultActionIdentifier` if the body was clicked.
    public func execute(userInfo: [AnyHashable: Any], actionIdentifier: String? = nil) {
        // 1. Shell command
        if let command = userInfo[UserInfoKey.execute] as? String {
            runner.run(command: command)
        }

        // 2. URL open
        if let urlString = userInfo[UserInfoKey.open] as? String {
            if let url = URL(string: urlString) {
                workspace.open(url)
            } else {
                fputs("nihil: invalid URL: \(urlString)\n", stderr)
            }
        }

        // 3. App activate
        if let bundleID = userInfo[UserInfoKey.activate] as? String {
            if let appURL = workspace.urlForApplication(withBundleIdentifier: bundleID) {
                workspace.open(appURL)
            } else {
                fputs("nihil: app not found: \(bundleID)\n", stderr)
            }
        }
    }
}
