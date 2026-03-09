/// All errors produced by nihil.
public enum NihilError: Error, Equatable {
    /// A feature that has been designed but not yet implemented.
    case notImplemented

    /// The user denied notification permission, or it has not been requested yet.
    case authorizationDenied

    /// An `--action` spec string could not be parsed.
    case invalidAction(String)

    /// No message was provided via `--message` or stdin.
    case noMessage

    /// Invalid combination of CLI flags (e.g. --remove with --message).
    case invalidOptions(String)
}
