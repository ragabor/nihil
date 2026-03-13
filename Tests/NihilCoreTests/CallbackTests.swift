import Foundation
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
        let userInfo: [AnyHashable: Any] = [
            CallbackExecutor.UserInfoKey.execute: "echo hello"
        ]
        executor.execute(userInfo: userInfo)
        XCTAssertEqual(runner.executedCommands, ["echo hello"])
    }

    func testExecute_withOpenKey_opensURL() throws {
        let urlString = "https://example.com"
        let expectedURL = try XCTUnwrap(URL(string: urlString))
        let userInfo: [AnyHashable: Any] = [
            CallbackExecutor.UserInfoKey.open: urlString
        ]
        executor.execute(userInfo: userInfo)
        XCTAssertEqual(workspace.openedURLs, [expectedURL])
    }

    func testExecute_withActivateKey_looksUpAndOpensApp() {
        let bundleID = "com.apple.Terminal"
        let appURL = URL(fileURLWithPath: "/Applications/Utilities/Terminal.app")
        workspace.appURLToReturn = appURL

        let userInfo: [AnyHashable: Any] = [
            CallbackExecutor.UserInfoKey.activate: bundleID
        ]
        executor.execute(userInfo: userInfo)
        XCTAssertEqual(workspace.lookedUpBundleIDs, [bundleID])
        XCTAssertEqual(workspace.openedURLs, [appURL])
    }

    func testExecute_withMultipleKeys_dispatchesAll() {
        let appURL = URL(fileURLWithPath: "/Applications/Utilities/Terminal.app")
        workspace.appURLToReturn = appURL

        let userInfo: [AnyHashable: Any] = [
            CallbackExecutor.UserInfoKey.execute: "make test",
            CallbackExecutor.UserInfoKey.activate: "com.apple.Terminal",
        ]
        executor.execute(userInfo: userInfo)
        XCTAssertEqual(runner.executedCommands.count, 1)
        XCTAssertEqual(workspace.lookedUpBundleIDs.count, 1)
    }

    func testExecute_withInvalidOpenURL_doesNotOpen() {
        // Control characters in the host make URL(string:) return nil.
        let userInfo: [AnyHashable: Any] = [
            CallbackExecutor.UserInfoKey.open: "http://\u{0001}.example.com"
        ]
        executor.execute(userInfo: userInfo)
        XCTAssertTrue(workspace.openedURLs.isEmpty)
    }

    func testExecute_withActivateKey_whenAppNotFound_doesNotOpen() {
        workspace.appURLToReturn = nil  // app not installed
        let userInfo: [AnyHashable: Any] = [
            CallbackExecutor.UserInfoKey.activate: "com.example.Missing"
        ]
        executor.execute(userInfo: userInfo)
        XCTAssertEqual(workspace.lookedUpBundleIDs, ["com.example.Missing"])
        XCTAssertTrue(workspace.openedURLs.isEmpty)
    }
}
