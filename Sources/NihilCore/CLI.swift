import ArgumentParser
import Foundation

// MARK: - Post mode (default)

/// Flags for posting a notification. All optional except message (may come from stdin).
///
/// Testing note: use PostOptions.parse([]) not PostOptions() — property wrappers are
/// unreadable until parse() has run.
public struct PostOptions: ParsableArguments {
    public init() {}

    @Option(help: "The notification body text. Reads from stdin if omitted.")
    public var message: String?

    @Option(help: "The notification title.")
    public var title: String?

    @Option(help: "The notification subtitle.")
    public var subtitle: String?

    @Option(
        name: .customLong("sound"),
        help: "Sound name (e.g. 'Basso'), or 'default' for the system default.")
    public var sound: String?

    @Option(help: "Group ID. Replaces any previously delivered notification with the same ID.")
    public var group: String?

    @Option(help: "URL to open when the notification body is clicked.")
    public var open: String?

    @Option(help: "Shell command to run when the notification body is clicked.")
    public var execute: String?

    @Option(
        name: .customLong("activate"),
        help: "Bundle ID of the app to bring to the foreground when the notification body is clicked.")
    public var activate: String?

    @Option(
        name: .customLong("action"),
        parsing: .unconditionalSingleValue,
        help: #"Action button spec: "label=<text>,type=<open|execute|activate>,value=<...>". Repeatable, max 3."#)
    public var actions: [String] = []

    @Flag(
        name: .customLong("ignore-dnd"),
        help: "Request Time Sensitive interruption level to show even when Focus is active.")
    public var ignoreDnD: Bool = false

    @Flag(
        name: .customLong("say"),
        help: "Speak the notification text aloud via speech synthesis.")
    public var say: Bool = false

    @Option(
        name: .customLong("say-text"),
        help: "Override text to speak (requires --say). If omitted, speaks the message body.")
    public var sayText: String?

    @Option(help: "Voice name for speech (e.g. 'Samantha'). Requires --say.")
    public var voice: String?
}

// MARK: - Management modes

/// Arguments for `nihil remove <groupID|ALL>`.
public struct RemoveOptions: ParsableArguments {
    public init() {}

    @Argument(help: "Group ID to remove, or ALL to remove everything.")
    public var groupID: String
}

/// Arguments for `nihil list <groupID|ALL>`.
public struct ListOptions: ParsableArguments {
    public init() {}

    @Argument(help: "Group ID to list, or ALL to list everything.")
    public var groupID: String
}

// MARK: - Dispatch enum

/// The resolved operating mode after parsing CLI arguments.
public enum NihilMode {
    case post(PostOptions)
    case remove(String)  // groupID
    case list(String)  // groupID
    case voices
}

// MARK: - Parser

/// Parse `args` into a `NihilMode`, or return `nil` for callback re-launch mode.
///
/// - Returns `nil` when `args` is empty (macOS re-launched nihil after a notification click).
/// - First arg `"remove"` → parses `RemoveOptions` from remaining args → `.remove(groupID)`.
/// - First arg `"list"`   → parses `ListOptions`  from remaining args → `.list(groupID)`.
/// - First arg `"post"` or any flag → parses `PostOptions` (strips `"post"` prefix if present)
///   → `.post(opts)`.
/// - On parse error, calls `exit(1)` via ArgumentParser's error reporting.
public func parseMode(
    _ args: [String] = Array(CommandLine.arguments.dropFirst())
) -> NihilMode? {
    guard !args.isEmpty else { return nil }

    switch args.first {
    case "remove":
        do {
            let opts = try RemoveOptions.parse(Array(args.dropFirst()))
            return .remove(opts.groupID)
        } catch {
            RemoveOptions.exit(withError: error)
        }
    case "list":
        do {
            let opts = try ListOptions.parse(Array(args.dropFirst()))
            return .list(opts.groupID)
        } catch {
            ListOptions.exit(withError: error)
        }
    case "voices":
        return .voices
    default:
        let postArgs = args.first == "post" ? Array(args.dropFirst()) : args
        do {
            let opts = try PostOptions.parse(postArgs)
            return .post(opts)
        } catch {
            PostOptions.exit(withError: error)
        }
    }
}
