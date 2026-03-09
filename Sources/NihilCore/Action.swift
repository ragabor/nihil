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

    /// A sanitized identifier derived from `label`.
    ///
    /// Lowercased with non-alphanumeric characters replaced by `_`.
    /// E.g. `"Open Logs"` → `"open_logs"`.
    public var identifier: String {
        label.lowercased()
            .map { ($0.isLetter || $0.isNumber) ? $0 : "_" }
            .map(String.init).joined()
    }
}

// MARK: - Parsing

extension NotificationAction {
    /// Parse a `--action` spec string into a `NotificationAction`.
    ///
    /// - Parameter spec: A comma-separated key=value string, e.g.
    ///   `"label=Open,type=open,value=https://example.com"`.
    ///   `value` must appear last; its content may contain commas.
    /// - Throws: `NihilError.invalidAction` if any required field is missing or invalid.
    public static func parse(_ spec: String) throws -> NotificationAction {
        guard !spec.isEmpty else {
            throw NihilError.invalidAction("Empty action spec")
        }

        guard let valueRange = spec.range(of: "value=") else {
            throw NihilError.invalidAction("Missing 'value' field in action spec: \(spec)")
        }

        let valueStr = String(spec[valueRange.upperBound...])
        guard !valueStr.isEmpty else {
            throw NihilError.invalidAction("Empty 'value' field in action spec: \(spec)")
        }

        let prefix = String(spec[..<valueRange.lowerBound])
        let (labelStr, typeStr) = parsePrefix(prefix)

        guard let label = labelStr, !label.isEmpty else {
            throw NihilError.invalidAction("Missing 'label' field in action spec: \(spec)")
        }

        guard let rawType = typeStr else {
            throw NihilError.invalidAction("Missing 'type' field in action spec: \(spec)")
        }

        guard let actionType = ActionType(rawValue: rawType) else {
            throw NihilError.invalidAction("Invalid type '\(rawType)'; expected open, execute, or activate")
        }

        return NotificationAction(label: label, type: actionType, value: valueStr)
    }

    /// Extract `label` and `type` values from the prefix portion of an action spec.
    private static func parsePrefix(_ prefix: String) -> (label: String?, type: String?) {
        var labelStr: String?
        var typeStr: String?
        for token in prefix.split(separator: ",", omittingEmptySubsequences: true) {
            let parts = token.split(separator: "=", maxSplits: 1)
            guard parts.count == 2 else { continue }
            switch String(parts[0]) {
            case "label": labelStr = String(parts[1])
            case "type": typeStr = String(parts[1])
            default: break
            }
        }
        return (labelStr, typeStr)
    }
}

// MARK: - UNNotificationAction conversion

extension NotificationAction {
    /// Convert this action into a `UNNotificationAction` for registration
    /// with `UNNotificationCategory`.
    ///
    /// The actual URL/command/bundle-ID is stored in the notification's
    /// `userInfo` and dispatched by `CallbackExecutor` when the button fires.
    public func toUNAction() -> UNNotificationAction {
        UNNotificationAction(identifier: identifier, title: label, options: [])
    }
}
