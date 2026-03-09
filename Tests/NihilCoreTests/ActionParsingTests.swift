import XCTest

@testable import NihilCore

/// Tests for `NotificationAction.parse()` and `toUNAction()`.
///
/// All tests in this file are currently in **TDD red state**: they express
/// the desired behaviour of a complete implementation, but will fail until
/// #004 (Implement Action.parse() and toUNAction()) is complete.
final class ActionParsingTests: XCTestCase {
    // MARK: - Parse — valid specs

    func testParse_validOpenAction() throws {
        // Currently throws NihilError.notImplemented (#004 not yet done).
        let action = try NotificationAction.parse("label=Open Logs,type=open,value=https://logs.example.com")
        XCTAssertEqual(action.label, "Open Logs")
        XCTAssertEqual(action.type, .open)
        XCTAssertEqual(action.value, "https://logs.example.com")
    }

    func testParse_validExecuteAction() throws {
        let action = try NotificationAction.parse("label=Deploy,type=execute,value=make deploy-prod")
        XCTAssertEqual(action.label, "Deploy")
        XCTAssertEqual(action.type, .execute)
        XCTAssertEqual(action.value, "make deploy-prod")
    }

    func testParse_validActivateAction() throws {
        let action = try NotificationAction.parse("label=Open Terminal,type=activate,value=com.apple.Terminal")
        XCTAssertEqual(action.label, "Open Terminal")
        XCTAssertEqual(action.type, .activate)
        XCTAssertEqual(action.value, "com.apple.Terminal")
    }

    // MARK: - Parse — error cases

    func testParse_missingLabel_throwsInvalidAction() throws {
        XCTAssertThrowsError(
            try NotificationAction.parse("type=open,value=https://example.com")
        ) { error in
            guard case NihilError.invalidAction = error else {
                XCTFail("Expected NihilError.invalidAction, got \(error)")
                return
            }
        }
    }

    func testParse_missingType_throwsInvalidAction() throws {
        XCTAssertThrowsError(
            try NotificationAction.parse("label=Open,value=https://example.com")
        ) { error in
            guard case NihilError.invalidAction = error else {
                XCTFail("Expected NihilError.invalidAction, got \(error)")
                return
            }
        }
    }

    func testParse_missingValue_throwsInvalidAction() throws {
        XCTAssertThrowsError(
            try NotificationAction.parse("label=Open,type=open")
        ) { error in
            guard case NihilError.invalidAction = error else {
                XCTFail("Expected NihilError.invalidAction, got \(error)")
                return
            }
        }
    }

    func testParse_invalidType_throwsInvalidAction() throws {
        XCTAssertThrowsError(
            try NotificationAction.parse("label=Open,type=launch,value=https://example.com")
        ) { error in
            guard case NihilError.invalidAction = error else {
                XCTFail("Expected NihilError.invalidAction, got \(error)")
                return
            }
        }
    }

    func testParse_emptySpec_throwsInvalidAction() throws {
        XCTAssertThrowsError(try NotificationAction.parse("")) { error in
            guard case NihilError.invalidAction = error else {
                XCTFail("Expected NihilError.invalidAction, got \(error)")
                return
            }
        }
    }

    // MARK: - toUNAction

    func testToUNAction_producesActionWithMatchingTitle() throws {
        let action = NotificationAction(label: "Open", type: .open, value: "https://example.com")
        let unAction = try action.toUNAction()
        XCTAssertEqual(unAction.title, "Open")
    }
}
