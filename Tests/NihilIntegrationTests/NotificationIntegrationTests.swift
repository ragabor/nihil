import UserNotifications
import XCTest

@testable import NihilCore

/// End-to-end integration tests that exercise `NotificationPoster` against the
/// real `UNUserNotificationCenter`.
///
/// ## Prerequisites
/// Before running these tests, nihil must have notification permission:
///   System Settings → Notifications → nihil → Allow Notifications
///
/// Run with:
///   make test-integration
///
/// These tests are **excluded from the default `make test` target** (`NihilCoreTests`)
/// and will not run in CI unless explicitly triggered.
///
/// ## TDD state
/// All tests in this file are in **red state** until the implementation tasks are
/// complete (#003, #004, #005, #006, #007). They fail because `NotificationPoster.post()`
/// currently throws `NihilError.notImplemented`.
final class NotificationIntegrationTests: XCTestCase {
    // swiftlint:disable:next implicitly_unwrapped_optional
    private var poster: NotificationPoster!
    private let testGroupID = "nihil.integration-test"

    override func setUp() async throws {
        try await super.setUp()
        // SystemNotificationCenter is safe to construct here — it accesses
        // UNUserNotificationCenter.current() lazily (only on method calls, not at init).
        poster = NotificationPoster(center: SystemNotificationCenter())

        // Clean up leftover notifications from any previous run.
        // NOTE: This will also crash if nihil.app isn't the host bundle.
        // When these tests are run via `make test-integration` after `make build`,
        // the binary is the nihil app bundle and UNUserNotificationCenter works.
        // When run via bare `swift test`, the test runner has no bundle and this crashes.
        await poster.remove(groupID: testGroupID)
        try await Task.sleep(for: .milliseconds(100))
    }

    override func tearDown() async throws {
        await poster?.remove(groupID: testGroupID)
        poster = nil
        try await super.tearDown()
    }

    // MARK: - Failing integration test (TDD red)

    /// Posts a notification and verifies it appears in the delivered list.
    ///
    /// Currently fails because `NotificationPoster.post()` throws `NihilError.notImplemented`.
    /// This test defines the acceptance criteria for task #003.
    func testPost_deliversNotification() async throws {
        let options = try PostOptions.parse([
            "--title", "nihil Integration Test",
            "--group", testGroupID,
        ])

        // This line currently throws NihilError.notImplemented.
        try await poster.post(message: "Integration test notification from nihil.", options: options)

        // Allow the OS a moment to move the notification to the delivered list.
        try await Task.sleep(for: .milliseconds(500))

        let delivered = await UNUserNotificationCenter.current().deliveredNotifications()
        let match = delivered.first { $0.request.identifier == testGroupID }

        XCTAssertNotNil(match, "Expected a delivered notification with identifier '\(testGroupID)'")
        XCTAssertEqual(match?.request.content.body, "Integration test notification from nihil.")
        XCTAssertEqual(match?.request.content.title, "nihil Integration Test")
    }

    /// Posting with the same group ID replaces the previous notification.
    func testPost_withSameGroupID_replacesExisting() async throws {
        let options = try PostOptions.parse(["--title", "nihil", "--group", testGroupID])

        try await poster.post(message: "First message", options: options)
        try await Task.sleep(for: .milliseconds(300))
        try await poster.post(message: "Second message", options: options)
        try await Task.sleep(for: .milliseconds(500))

        let delivered = await UNUserNotificationCenter.current().deliveredNotifications()
        let matches = delivered.filter { $0.request.identifier == testGroupID }

        XCTAssertEqual(matches.count, 1, "Expected exactly one notification for group '\(testGroupID)'")
        XCTAssertEqual(matches.first?.request.content.body, "Second message")
    }

    /// Removing a notification by group ID removes it from the delivered list.
    func testRemove_byGroupID_removesNotification() async throws {
        let options = try PostOptions.parse(["--group", testGroupID])
        try await poster.post(message: "To be removed", options: options)
        try await Task.sleep(for: .milliseconds(300))

        await poster.remove(groupID: testGroupID)

        let delivered = await UNUserNotificationCenter.current().deliveredNotifications()
        let match = delivered.first { $0.request.identifier == testGroupID }
        XCTAssertNil(match, "Notification should have been removed")
    }
}
