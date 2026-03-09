import UserNotifications

// MARK: - Protocol

/// Abstraction over `UNUserNotificationCenter` so `NotificationPoster`
/// can be unit-tested with a mock center rather than the real system center.
public protocol NotificationCenterInterface {
    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool
    func add(_ request: UNNotificationRequest) async throws
    func deliveredNotifications() async -> [UNNotification]
    func removeDeliveredNotifications(withIdentifiers identifiers: [String])
    func removeAllDeliveredNotifications()
    func setNotificationCategories(_ categories: Set<UNNotificationCategory>)
}

// MARK: - System implementation

/// Wraps `UNUserNotificationCenter.current()` to conform to `NotificationCenterInterface`.
///
/// `.current()` is accessed lazily (via a computed property) rather than at init time,
/// because `UNUserNotificationCenter.current()` requires an app bundle context and will
/// crash if called from a Swift test runner.
public struct SystemNotificationCenter: NotificationCenterInterface {
    public init() {}

    private var center: UNUserNotificationCenter { .current() }

    public func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool {
        try await center.requestAuthorization(options: options)
    }

    public func add(_ request: UNNotificationRequest) async throws {
        try await center.add(request)
    }

    public func deliveredNotifications() async -> [UNNotification] {
        await center.deliveredNotifications()
    }

    public func removeDeliveredNotifications(withIdentifiers identifiers: [String]) {
        center.removeDeliveredNotifications(withIdentifiers: identifiers)
    }

    public func removeAllDeliveredNotifications() {
        center.removeAllDeliveredNotifications()
    }

    public func setNotificationCategories(_ categories: Set<UNNotificationCategory>) {
        center.setNotificationCategories(categories)
    }
}

// MARK: - NotificationPoster

/// Posts, removes, and lists notifications via the injected `NotificationCenterInterface`.
///
/// The real `UNUserNotificationCenter` is used in production; a mock is injected in tests.
public final class NotificationPoster {
    private let center: NotificationCenterInterface

    public init(center: NotificationCenterInterface = SystemNotificationCenter()) {
        self.center = center
    }

    // MARK: - Post

    /// Request authorization (if needed) and post a notification.
    ///
    /// - Parameters:
    ///   - message: The notification body text.
    ///   - options: The full parsed `CLIOptions` (title, subtitle, sound, group, actions, etc.)
    /// - Throws: `NihilError.authorizationDenied` if the user has not granted permission.
    ///           `NihilError.notImplemented` until #003 is complete.
    public func post(message: String, options: CLIOptions) async throws {
        throw NihilError.notImplemented
    }

    // MARK: - Remove

    /// Remove delivered notifications matching `groupID`, or all if `groupID == "ALL"`.
    public func remove(groupID: String) async {
        // TODO: implement (#003)
    }

    // MARK: - List

    /// Return delivered notifications matching `groupID`, or all if `groupID == "ALL"`.
    public func list(groupID: String) async -> [UNNotification] {
        // TODO: implement (#003)
        return []
    }
}
