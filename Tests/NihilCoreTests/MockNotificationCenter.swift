import UserNotifications

@testable import NihilCore

final class MockNotificationCenter: NotificationCenterInterface {
    var authResult: Bool = true
    var authError: Error?

    var addedRequests: [UNNotificationRequest] = []
    var removedIdentifiers: [[String]] = []
    var removeAllCalled = false
    var stubbedDelivered: [UNNotification] = []

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool {
        if let error = authError { throw error }
        return authResult
    }

    func add(_ request: UNNotificationRequest) async throws {
        addedRequests.append(request)
    }

    func deliveredNotifications() async -> [UNNotification] {
        stubbedDelivered
    }

    func removeDeliveredNotifications(withIdentifiers identifiers: [String]) {
        removedIdentifiers.append(identifiers)
    }

    func removeAllDeliveredNotifications() {
        removeAllCalled = true
    }

    var capturedCategories: [Set<UNNotificationCategory>] = []

    func setNotificationCategories(_ categories: Set<UNNotificationCategory>) {
        capturedCategories.append(categories)
    }
}
