import Foundation
import UserNotifications
import XCTest

@testable import NihilCore

// MARK: - Mocks

final class MockWorkspace: WorkspaceInterface {
    var openedURLs: [URL] = []
    var lookedUpBundleIDs: [String] = []
    var appURLToReturn: URL?

    func open(_ url: URL) -> Bool {
        openedURLs.append(url)
        return true
    }

    func urlForApplication(withBundleIdentifier bundleID: String) -> URL? {
        lookedUpBundleIDs.append(bundleID)
        return appURLToReturn
    }
}

final class MockCommandRunner: CommandRunnerInterface {
    var executedCommands: [String] = []
    var exitCodeToReturn: Int32 = 0

    func run(command: String) -> Int32 {
        executedCommands.append(command)
        return exitCodeToReturn
    }
}

// MARK: - Tests

private typealias Keys = CallbackExecutor.UserInfoKey

final class CallbackTests: XCTestCase {
    // swiftlint:disable implicitly_unwrapped_optional
    var workspace: MockWorkspace!
    var runner: MockCommandRunner!
    var executor: CallbackExecutor!
    // swiftlint:enable implicitly_unwrapped_optional

    override func setUp() {
        super.setUp()
        workspace = MockWorkspace()
        runner = MockCommandRunner()
        executor = CallbackExecutor(workspace: workspace, runner: runner)
    }

    // MARK: - Smoke test (passes immediately — stub does nothing)

    func testExecute_withEmptyUserInfo_doesNotCrash() {
        executor.execute(userInfo: [:])
        // If we get here without crashing, the stub is safe.
    }

    // MARK: - Desired behaviour (TDD red — will pass once #006 is implemented)

    func testExecute_withExecuteKey_runsShellCommand() {
        let userInfo: [AnyHashable: Any] = [Keys.execute: "echo hello"]
        executor.execute(userInfo: userInfo)
        XCTAssertEqual(runner.executedCommands, ["echo hello"])
    }

    func testExecute_withOpenKey_opensURL() throws {
        let urlString = "https://example.com"
        let expectedURL = try XCTUnwrap(URL(string: urlString))
        let userInfo: [AnyHashable: Any] = [Keys.open: urlString]
        executor.execute(userInfo: userInfo)
        XCTAssertEqual(workspace.openedURLs, [expectedURL])
    }

    func testExecute_withActivateKey_looksUpAndOpensApp() {
        let bundleID = "com.apple.Terminal"
        let appURL = URL(fileURLWithPath: "/Applications/Utilities/Terminal.app")
        workspace.appURLToReturn = appURL

        let userInfo: [AnyHashable: Any] = [Keys.activate: bundleID]
        executor.execute(userInfo: userInfo)
        XCTAssertEqual(workspace.lookedUpBundleIDs, [bundleID])
        XCTAssertEqual(workspace.openedURLs, [appURL])
    }

    func testExecute_withMultipleKeys_dispatchesAll() {
        let appURL = URL(fileURLWithPath: "/Applications/Utilities/Terminal.app")
        workspace.appURLToReturn = appURL

        let userInfo: [AnyHashable: Any] = [
            Keys.execute: "make test",
            Keys.activate: "com.apple.Terminal",
        ]
        executor.execute(userInfo: userInfo)
        XCTAssertEqual(runner.executedCommands.count, 1)
        XCTAssertEqual(workspace.lookedUpBundleIDs.count, 1)
    }

    func testExecute_withInvalidOpenURL_doesNotOpen() {
        // Control characters in the host make URL(string:) return nil.
        let userInfo: [AnyHashable: Any] = [Keys.open: "http://\u{0001}.example.com"]
        executor.execute(userInfo: userInfo)
        XCTAssertTrue(workspace.openedURLs.isEmpty)
    }

    func testExecute_withActivateKey_whenAppNotFound_doesNotOpen() {
        workspace.appURLToReturn = nil  // app not installed
        let userInfo: [AnyHashable: Any] = [Keys.activate: "com.example.Missing"]
        executor.execute(userInfo: userInfo)
        XCTAssertEqual(workspace.lookedUpBundleIDs, ["com.example.Missing"])
        XCTAssertTrue(workspace.openedURLs.isEmpty)
    }

    // MARK: - Action identifier routing

    func testExecute_withDefaultActionIdentifier_dispatchesBodyClickKeys() {
        let userInfo: [AnyHashable: Any] = [Keys.execute: "echo body"]
        executor.execute(userInfo: userInfo, actionIdentifier: UNNotificationDefaultActionIdentifier)
        XCTAssertEqual(runner.executedCommands, ["echo body"])
    }

    func testExecute_withNilActionIdentifier_dispatchesBodyClickKeys() {
        let userInfo: [AnyHashable: Any] = [Keys.execute: "echo nil-path"]
        executor.execute(userInfo: userInfo, actionIdentifier: nil)
        XCTAssertEqual(runner.executedCommands, ["echo nil-path"])
    }

    func testExecute_withDismissActionIdentifier_doesNotDispatch() {
        let userInfo: [AnyHashable: Any] = [Keys.execute: "echo should-not-run"]
        executor.execute(userInfo: userInfo, actionIdentifier: UNNotificationDismissActionIdentifier)
        XCTAssertTrue(runner.executedCommands.isEmpty)
        XCTAssertTrue(workspace.openedURLs.isEmpty)
    }

    func testExecute_withButtonAction_execute_runsCommand() {
        let userInfo: [AnyHashable: Any] = [
            Keys.actionPrefix + "deploy": "make prod",
            Keys.actionPrefix + "deploy" + Keys.actionTypeSuffix: "execute",
        ]
        executor.execute(userInfo: userInfo, actionIdentifier: "deploy")
        XCTAssertEqual(runner.executedCommands, ["make prod"])
    }

    func testExecute_withButtonAction_open_opensURL() throws {
        let urlString = "https://logs.example.com"
        let expectedURL = try XCTUnwrap(URL(string: urlString))
        let userInfo: [AnyHashable: Any] = [
            Keys.actionPrefix + "view_logs": urlString,
            Keys.actionPrefix + "view_logs" + Keys.actionTypeSuffix: "open",
        ]
        executor.execute(userInfo: userInfo, actionIdentifier: "view_logs")
        XCTAssertEqual(workspace.openedURLs, [expectedURL])
    }

    func testExecute_withButtonAction_activate_activatesApp() {
        let appURL = URL(fileURLWithPath: "/Applications/Utilities/Terminal.app")
        workspace.appURLToReturn = appURL
        let userInfo: [AnyHashable: Any] = [
            Keys.actionPrefix + "terminal": "com.apple.Terminal",
            Keys.actionPrefix + "terminal" + Keys.actionTypeSuffix: "activate",
        ]
        executor.execute(userInfo: userInfo, actionIdentifier: "terminal")
        XCTAssertEqual(workspace.lookedUpBundleIDs, ["com.apple.Terminal"])
        XCTAssertEqual(workspace.openedURLs, [appURL])
    }

    func testExecute_withButtonAction_doesNotDispatchBodyCallbacks() {
        let userInfo: [AnyHashable: Any] = [
            Keys.execute: "echo body-should-not-run",
            Keys.actionPrefix + "deploy": "make prod",
            Keys.actionPrefix + "deploy" + Keys.actionTypeSuffix: "execute",
        ]
        executor.execute(userInfo: userInfo, actionIdentifier: "deploy")
        XCTAssertEqual(runner.executedCommands, ["make prod"])
    }

    func testExecute_withButtonAction_missingTypeKey_doesNotCrash() {
        let userInfo: [AnyHashable: Any] = [
            Keys.actionPrefix + "deploy": "make prod"
                // no .type key
        ]
        executor.execute(userInfo: userInfo, actionIdentifier: "deploy")
        XCTAssertTrue(runner.executedCommands.isEmpty)
        XCTAssertTrue(workspace.openedURLs.isEmpty)
    }

    func testExecute_withButtonAction_invalidOpenURL_doesNotOpen() {
        let userInfo: [AnyHashable: Any] = [
            Keys.actionPrefix + "link": "http://\u{0001}.example.com",
            Keys.actionPrefix + "link" + Keys.actionTypeSuffix: "open",
        ]
        executor.execute(userInfo: userInfo, actionIdentifier: "link")
        XCTAssertTrue(workspace.openedURLs.isEmpty)
    }

    func testExecute_withButtonAction_appNotFound_doesNotOpen() {
        workspace.appURLToReturn = nil
        let userInfo: [AnyHashable: Any] = [
            Keys.actionPrefix + "myapp": "com.example.Missing",
            Keys.actionPrefix + "myapp" + Keys.actionTypeSuffix: "activate",
        ]
        executor.execute(userInfo: userInfo, actionIdentifier: "myapp")
        XCTAssertEqual(workspace.lookedUpBundleIDs, ["com.example.Missing"])
        XCTAssertTrue(workspace.openedURLs.isEmpty)
    }
}
