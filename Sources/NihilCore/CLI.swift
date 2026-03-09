import ArgumentParser
import Foundation

/// All command-line options accepted by nihil.
///
/// Uses GNU-style `--double-dash` flags via swift-argument-parser.
///
/// **Testing note**: Do not call `CLIOptions()` directly — ArgumentParser property
/// wrappers are unreadable on a raw-initialized instance. Use `CLIOptions.parse([])`
/// to get a fully initialized instance with all defaults applied.
public struct CLIOptions: ParsableArguments {
    // Required by ParsableArguments. Do not call directly — property wrappers are
    // unreadable until the instance has been through parse(). Use CLIOptions.parse([]).
    public init() {}

    // MARK: - Notification content

    @Option(help: "The notification body text. Reads from stdin if omitted.")
    public var message: String?

    @Option(help: "The notification title.")
    public var title: String?

    @Option(help: "The notification subtitle.")
    public var subtitle: String?

    @Option(name: .customLong("sound"), help: "Sound name (e.g. 'Basso'), or 'default' for the system default.")
    public var sound: String?

    // MARK: - Grouping

    @Option(help: "Group ID. Replaces any previously delivered notification with the same ID.")
    public var group: String?

    @Option(help: "Remove delivered notifications by group ID, or 'ALL' to remove everything.")
    public var remove: String?

    @Option(help: "List delivered notifications by group ID, or 'ALL'. Outputs tab-separated rows.")
    public var list: String?

    // MARK: - Click callbacks (applied when the notification body is clicked)

    @Option(help: "URL to open when the notification body is clicked.")
    public var open: String?

    @Option(help: "Shell command to run when the notification body is clicked.")
    public var execute: String?

    @Option(
        name: .customLong("activate"),
        help: "Bundle ID of the app to bring to the foreground when the notification body is clicked."
    )
    public var activate: String?

    // MARK: - Action buttons

    @Option(
        name: .customLong("action"),
        parsing: .unconditionalSingleValue,
        help: #"Action button spec: "label=<text>,type=<open|execute|activate>,value=<...>". Repeatable, max 3."#
    )
    public var actions: [String] = []

    // MARK: - Behaviour

    @Flag(
        name: .customLong("ignore-dnd"),
        help: "Request Time Sensitive interruption level to show even when Focus is active."
    )
    public var ignoreDnD: Bool = false

    // MARK: - Validation

    /// Called automatically by swift-argument-parser after parsing completes.
    public mutating func validate() throws {
        try validateMutualExclusion()
    }

    /// Throws `NihilError.invalidOptions` if management flags and posting flags coexist.
    public func validateMutualExclusion() throws {
        if remove != nil && list != nil {
            throw NihilError.invalidOptions("--remove and --list are mutually exclusive")
        }

        let isManagement = remove != nil || list != nil
        guard isManagement else { return }

        if message != nil { throw NihilError.invalidOptions("--message cannot be combined with --remove or --list") }
        if title != nil { throw NihilError.invalidOptions("--title cannot be combined with --remove or --list") }
        if subtitle != nil { throw NihilError.invalidOptions("--subtitle cannot be combined with --remove or --list") }
        if sound != nil { throw NihilError.invalidOptions("--sound cannot be combined with --remove or --list") }
        if group != nil { throw NihilError.invalidOptions("--group cannot be combined with --remove or --list") }
        if open != nil { throw NihilError.invalidOptions("--open cannot be combined with --remove or --list") }
        if execute != nil { throw NihilError.invalidOptions("--execute cannot be combined with --remove or --list") }
        if activate != nil { throw NihilError.invalidOptions("--activate cannot be combined with --remove or --list") }
        if !actions.isEmpty { throw NihilError.invalidOptions("--action cannot be combined with --remove or --list") }
        if ignoreDnD { throw NihilError.invalidOptions("--ignore-dnd cannot be combined with --remove or --list") }
    }
}
