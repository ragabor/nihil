import UserNotifications
import XCTest

@testable import NihilCore

// MARK: - Mock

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

// MARK: - Tests

final class NotificationPosterTests: XCTestCase {
    // swiftlint:disable implicitly_unwrapped_optional
    var mock: MockNotificationCenter!
    var poster: NotificationPoster!
    // swiftlint:enable implicitly_unwrapped_optional

    override func setUp() {
        super.setUp()
        mock = MockNotificationCenter()
        poster = NotificationPoster(center: mock)
    }

    // MARK: - post()

    func testPost_requestsAuthorization() async throws {
        let opts = try PostOptions.parse(["--message", "hello"])
        try await poster.post(message: "hello", options: opts)
        XCTAssertEqual(mock.addedRequests.count, 1)
    }

    func testPost_whenAuthDenied_throwsAuthorizationDenied() async throws {
        mock.authResult = false
        let opts = try PostOptions.parse([])
        do {
            try await poster.post(message: "hello", options: opts)
            XCTFail("Expected authorizationDenied error")
        } catch NihilError.authorizationDenied {
            // expected
        }
    }

    func testPost_setsTitle() async throws {
        let opts = try PostOptions.parse(["--title", "nihil Test"])
        try await poster.post(message: "body", options: opts)
        XCTAssertEqual(mock.addedRequests[0].content.title, "nihil Test")
    }

    func testPost_defaultsTitle_toTerminal() async throws {
        let opts = try PostOptions.parse([])
        try await poster.post(message: "body", options: opts)
        XCTAssertEqual(mock.addedRequests[0].content.title, "Terminal")
    }

    func testPost_setsBody() async throws {
        let opts = try PostOptions.parse([])
        try await poster.post(message: "the body text", options: opts)
        XCTAssertEqual(mock.addedRequests[0].content.body, "the body text")
    }

    func testPost_withGroup_usesGroupIDAsIdentifier() async throws {
        let opts = try PostOptions.parse(["--group", "ci-build"])
        try await poster.post(message: "msg", options: opts)
        XCTAssertEqual(mock.addedRequests[0].identifier, "ci-build")
    }

    func testPost_withoutGroup_usesUUID() async throws {
        let opts = try PostOptions.parse([])
        try await poster.post(message: "msg", options: opts)
        let id = mock.addedRequests[0].identifier
        XCTAssertNotNil(UUID(uuidString: id), "identifier should be a valid UUID, got: \(id)")
    }

    func testPost_withIgnoreDnD_setsTimeSensitiveLevel() async throws {
        let opts = try PostOptions.parse(["--ignore-dnd"])
        try await poster.post(message: "msg", options: opts)
        XCTAssertEqual(mock.addedRequests[0].content.interruptionLevel, .timeSensitive)
    }

    func testPost_storesExecuteInUserInfo() async throws {
        let opts = try PostOptions.parse(["--execute", "make test"])
        try await poster.post(message: "msg", options: opts)
        let userInfo = mock.addedRequests[0].content.userInfo
        XCTAssertEqual(userInfo[CallbackExecutor.UserInfoKey.execute] as? String, "make test")
    }

    func testPost_storesOpenInUserInfo() async throws {
        let opts = try PostOptions.parse(["--open", "https://example.com"])
        try await poster.post(message: "msg", options: opts)
        let userInfo = mock.addedRequests[0].content.userInfo
        XCTAssertEqual(userInfo[CallbackExecutor.UserInfoKey.open] as? String, "https://example.com")
    }

    func testPost_storesActivateInUserInfo() async throws {
        let opts = try PostOptions.parse(["--activate", "com.apple.Terminal"])
        try await poster.post(message: "msg", options: opts)
        let userInfo = mock.addedRequests[0].content.userInfo
        XCTAssertEqual(userInfo[CallbackExecutor.UserInfoKey.activate] as? String, "com.apple.Terminal")
    }

    func testPost_storesGroupInUserInfo() async throws {
        let opts = try PostOptions.parse(["--group", "my-group"])
        try await poster.post(message: "msg", options: opts)
        let userInfo = mock.addedRequests[0].content.userInfo
        XCTAssertEqual(userInfo[CallbackExecutor.UserInfoKey.group] as? String, "my-group")
    }

    // MARK: - post() action wiring

    func testPost_withOneAction_registersCategoryOnce() async throws {
        let opts = try PostOptions.parse(["--action", "label=Deploy,type=execute,value=make deploy-prod"])
        try await poster.post(message: "msg", options: opts)
        XCTAssertEqual(mock.capturedCategories.count, 1)
    }

    func testPost_withOneAction_setsCategoryIdentifier() async throws {
        let spec = "label=Deploy,type=execute,value=make deploy-prod"
        let opts = try PostOptions.parse(["--group", "ci", "--action", spec])
        try await poster.post(message: "msg", options: opts)
        let request = mock.addedRequests[0]
        XCTAssertEqual(request.content.categoryIdentifier, request.identifier)
    }

    func testPost_withOneAction_storesActionPayloadInUserInfo() async throws {
        let opts = try PostOptions.parse(["--action", "label=Deploy,type=execute,value=make deploy-prod"])
        try await poster.post(message: "msg", options: opts)
        let userInfo = mock.addedRequests[0].content.userInfo
        XCTAssertEqual(userInfo["nihil.action.deploy"] as? String, "make deploy-prod")
    }

    func testPost_withNoActions_doesNotRegisterCategory() async throws {
        let opts = try PostOptions.parse([])
        try await poster.post(message: "msg", options: opts)
        XCTAssertTrue(mock.capturedCategories.isEmpty)
    }

    func testPost_withMoreThan3Actions_throwsInvalidAction() async throws {
        let opts = try PostOptions.parse([
            "--action", "label=A,type=execute,value=cmd-a",
            "--action", "label=B,type=execute,value=cmd-b",
            "--action", "label=C,type=execute,value=cmd-c",
            "--action", "label=D,type=execute,value=cmd-d",
        ])
        do {
            try await poster.post(message: "msg", options: opts)
            XCTFail("Expected NihilError.invalidAction")
        } catch NihilError.invalidAction {
            // expected
        }
    }

    // MARK: - remove()

    func testRemove_byGroupID_callsRemoveWithIdentifier() async {
        await poster.remove(groupID: "ci-build")
        XCTAssertEqual(mock.removedIdentifiers, [["ci-build"]])
        XCTAssertFalse(mock.removeAllCalled)
    }

    func testRemove_ALL_callsRemoveAll() async {
        await poster.remove(groupID: NotificationPoster.allGroups)
        XCTAssertTrue(mock.removeAllCalled)
        XCTAssertTrue(mock.removedIdentifiers.isEmpty)
    }

    // MARK: - list()

    func testList_ALL_returnsAll() async {
        let result = await poster.list(groupID: NotificationPoster.allGroups)
        // stubbedDelivered is empty; verify we get all (empty) without filtering
        XCTAssertEqual(result.count, mock.stubbedDelivered.count)
    }

    func testList_byGroupID_returnsEmpty_whenNoMatch() async {
        // UNNotification has no public initializer; stub is empty.
        // Filtering logic for non-empty sets is verified by integration tests.
        let result = await poster.list(groupID: "some-group")
        XCTAssertTrue(result.isEmpty)
    }
}
