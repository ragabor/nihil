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
    /// Sentinel group ID meaning "all delivered notifications".
    public static let allGroups = "ALL"

    private let center: NotificationCenterInterface

    public init(center: NotificationCenterInterface = SystemNotificationCenter()) {
        self.center = center
    }

    // MARK: - Post

    /// Request authorization (if needed) and post a notification.
    ///
    /// - Parameters:
    ///   - message: The notification body text.
    ///   - options: The parsed `PostOptions` (title, subtitle, sound, group, actions, etc.)
    /// - Throws: `NihilError.authorizationDenied` if the user has not granted permission.
    public func post(message: String, options: PostOptions) async throws {
        let granted = try await center.requestAuthorization(options: [.alert, .sound, .badge])
        guard granted else { throw NihilError.authorizationDenied }

        let content = UNMutableNotificationContent()
        content.title = options.title ?? "Terminal"
        content.subtitle = options.subtitle ?? ""
        content.body = message

        if let sound = options.sound {
            content.sound =
                sound == "default"
                ? .default
                : UNNotificationSound(named: UNNotificationSoundName(sound))
        }

        if options.ignoreDnD {
            content.interruptionLevel = .timeSensitive
        }

        var userInfo: [String: String] = [:]
        let identifier: String
        if let group = options.group {
            identifier = group
            userInfo[CallbackExecutor.UserInfoKey.group] = group
        } else {
            identifier = UUID().uuidString
        }
        if let execute = options.execute { userInfo[CallbackExecutor.UserInfoKey.execute] = execute }
        if let open = options.open { userInfo[CallbackExecutor.UserInfoKey.open] = open }
        if let activate = options.activate { userInfo[CallbackExecutor.UserInfoKey.activate] = activate }

        let parsedActions = try options.actions.map { try NotificationAction.parse($0) }
        guard parsedActions.count <= 3 else {
            throw NihilError.invalidAction(
                "Maximum 3 action buttons per notification, got \(parsedActions.count)"
            )
        }
        for action in parsedActions {
            userInfo[CallbackExecutor.UserInfoKey.actionPrefix + action.identifier] = action.value
            userInfo[
                CallbackExecutor.UserInfoKey.actionPrefix
                    + action.identifier
                    + CallbackExecutor.UserInfoKey.actionTypeSuffix
            ] = action.type.rawValue
        }
        content.userInfo = userInfo

        if !parsedActions.isEmpty {
            let unActions = parsedActions.map { $0.toUNAction() }
            let category = UNNotificationCategory(
                identifier: identifier,
                actions: unActions,
                intentIdentifiers: [],
                options: []
            )
            center.setNotificationCategories([category])
            content.categoryIdentifier = identifier
        }

        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        try await center.add(request)
    }

    // MARK: - Remove

    /// Remove delivered notifications matching `groupID`, or all if `groupID == allGroups`.
    public func remove(groupID: String) async {
        if groupID == Self.allGroups {
            center.removeAllDeliveredNotifications()
        } else {
            center.removeDeliveredNotifications(withIdentifiers: [groupID])
        }
    }

    // MARK: - List

    /// Return delivered notifications matching `groupID`, or all if `groupID == allGroups`.
    public func list(groupID: String) async -> [UNNotification] {
        let all = await center.deliveredNotifications()
        if groupID == Self.allGroups { return all }
        return all.filter { $0.request.identifier == groupID }
    }
}
