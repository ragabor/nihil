import UserNotifications

/// A parsed action button definition from a `--action` CLI flag.
///
/// Spec format: `"label=<text>,type=<open|execute|activate>,value=<...>"`
///
/// Example:
/// ```
/// --action "label=Open Logs,type=open,value=https://logs.example.com"
/// --action "label=Deploy,type=execute,value=make deploy-prod"
/// ```
public struct NotificationAction {
    public let label: String
    public let type: ActionType
    public let value: String

    public enum ActionType: String {
        case open
        case execute
        case activate
    }
}

// MARK: - Parsing

extension NotificationAction {
    /// Parse a `--action` spec string into a `NotificationAction`.
    ///
    /// - Parameter spec: A comma-separated key=value string, e.g.
    ///   `"label=Open,type=open,value=https://example.com"`.
    /// - Throws: `NihilError.notImplemented` until #004 is complete.
    public static func parse(_ spec: String) throws -> NotificationAction {
        throw NihilError.notImplemented
    }
}

// MARK: - UNNotificationAction conversion

extension NotificationAction {
    /// Convert this action into a `UNNotificationAction` for registration
    /// with `UNNotificationCategory`.
    ///
    /// The actual URL/command/bundle-ID is stored in the notification's
    /// `userInfo` and dispatched by `CallbackExecutor` when the button fires.
    ///
    /// - Throws: `NihilError.notImplemented` until #004 is complete.
    public func toUNAction() throws -> UNNotificationAction {
        throw NihilError.notImplemented
    }
}
