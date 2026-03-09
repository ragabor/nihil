import XCTest

@testable import NihilCore

final class CLIParsingTests: XCTestCase {
    // MARK: - Defaults
    // Use parse([]) rather than CLIOptions() — property wrappers are unreadable
    // on a raw-initialized ParsableArguments instance (no parsing has occurred).

    func testDefaultTitle_isNil() throws {
        let opts = try CLIOptions.parse([])
        XCTAssertNil(opts.title)
    }

    func testDefaultMessage_isNil() throws {
        let opts = try CLIOptions.parse([])
        XCTAssertNil(opts.message)
    }

    func testDefaultSubtitle_isNil() throws {
        let opts = try CLIOptions.parse([])
        XCTAssertNil(opts.subtitle)
    }

    func testDefaultSound_isNil() throws {
        let opts = try CLIOptions.parse([])
        XCTAssertNil(opts.sound)
    }

    func testDefaultGroup_isNil() throws {
        let opts = try CLIOptions.parse([])
        XCTAssertNil(opts.group)
    }

    func testDefaultIgnoreDnD_isFalse() throws {
        let opts = try CLIOptions.parse([])
        XCTAssertFalse(opts.ignoreDnD)
    }

    func testDefaultActions_isEmpty() throws {
        let opts = try CLIOptions.parse([])
        XCTAssertTrue(opts.actions.isEmpty)
    }

    // MARK: - Parsing from argument arrays

    func testMessage_isParsed() throws {
        let opts = try CLIOptions.parse(["--message", "Hello, world!"])
        XCTAssertEqual(opts.message, "Hello, world!")
    }

    func testTitle_isParsed() throws {
        let opts = try CLIOptions.parse(["--message", "x", "--title", "My App"])
        XCTAssertEqual(opts.title, "My App")
    }

    func testSubtitle_isParsed() throws {
        let opts = try CLIOptions.parse(["--message", "x", "--subtitle", "Sub"])
        XCTAssertEqual(opts.subtitle, "Sub")
    }

    func testSound_isParsed() throws {
        let opts = try CLIOptions.parse(["--message", "x", "--sound", "default"])
        XCTAssertEqual(opts.sound, "default")
    }

    func testGroup_isParsed() throws {
        let opts = try CLIOptions.parse(["--message", "x", "--group", "ci-build"])
        XCTAssertEqual(opts.group, "ci-build")
    }

    func testIgnoreDnD_isParsed() throws {
        let opts = try CLIOptions.parse(["--message", "x", "--ignore-dnd"])
        XCTAssertTrue(opts.ignoreDnD)
    }

    func testOpen_isParsed() throws {
        let opts = try CLIOptions.parse(["--message", "x", "--open", "https://example.com"])
        XCTAssertEqual(opts.open, "https://example.com")
    }

    func testExecute_isParsed() throws {
        let opts = try CLIOptions.parse(["--message", "x", "--execute", "make test"])
        XCTAssertEqual(opts.execute, "make test")
    }

    func testActivate_isParsed() throws {
        let opts = try CLIOptions.parse(["--message", "x", "--activate", "com.apple.Terminal"])
        XCTAssertEqual(opts.activate, "com.apple.Terminal")
    }

    func testMultipleActions_areParsed() throws {
        let opts = try CLIOptions.parse([
            "--message", "x",
            "--action", "label=Open,type=open,value=https://example.com",
            "--action", "label=Run,type=execute,value=make test",
        ])
        XCTAssertEqual(opts.actions.count, 2)
    }

    func testRemove_isParsed() throws {
        let opts = try CLIOptions.parse(["--remove", "my-group"])
        XCTAssertEqual(opts.remove, "my-group")
    }

    func testList_isParsed() throws {
        let opts = try CLIOptions.parse(["--list", "ALL"])
        XCTAssertEqual(opts.list, "ALL")
    }

    // MARK: - Mutual exclusion: integration (parse() calls validate() automatically)

    func testRemoveWithMessage_throws() {
        XCTAssertThrowsError(try CLIOptions.parse(["--remove", "ALL", "--message", "hi"]))
    }

    func testRemoveWithTitle_throws() {
        XCTAssertThrowsError(try CLIOptions.parse(["--remove", "ALL", "--title", "My App"]))
    }

    func testRemoveWithSubtitle_throws() {
        XCTAssertThrowsError(try CLIOptions.parse(["--remove", "ALL", "--subtitle", "Sub"]))
    }

    func testRemoveWithSound_throws() {
        XCTAssertThrowsError(try CLIOptions.parse(["--remove", "ALL", "--sound", "default"]))
    }

    func testRemoveWithGroup_throws() {
        XCTAssertThrowsError(try CLIOptions.parse(["--remove", "ALL", "--group", "g"]))
    }

    func testRemoveWithOpen_throws() {
        XCTAssertThrowsError(try CLIOptions.parse(["--remove", "ALL", "--open", "https://x.com"]))
    }

    func testRemoveWithExecute_throws() {
        XCTAssertThrowsError(try CLIOptions.parse(["--remove", "ALL", "--execute", "make test"]))
    }

    func testRemoveWithActivate_throws() {
        XCTAssertThrowsError(try CLIOptions.parse(["--remove", "ALL", "--activate", "com.apple.Safari"]))
    }

    func testRemoveWithAction_throws() {
        XCTAssertThrowsError(
            try CLIOptions.parse(["--remove", "ALL", "--action", "label=X,type=open,value=y"])
        )
    }

    func testRemoveWithIgnoreDnD_throws() {
        XCTAssertThrowsError(try CLIOptions.parse(["--remove", "ALL", "--ignore-dnd"]))
    }

    func testListWithMessage_throws() {
        XCTAssertThrowsError(try CLIOptions.parse(["--list", "ALL", "--message", "hi"]))
    }

    func testRemoveAndList_throws() {
        XCTAssertThrowsError(try CLIOptions.parse(["--remove", "ALL", "--list", "ALL"]))
    }

    func testRemoveAlone_succeeds() {
        XCTAssertNoThrow(try CLIOptions.parse(["--remove", "ALL"]))
    }

    func testListAlone_succeeds() {
        XCTAssertNoThrow(try CLIOptions.parse(["--list", "ALL"]))
    }

    // MARK: - Mutual exclusion: unit (validateMutualExclusion() for typed error assertions)

    func testRemoveWithMessage_throwsInvalidOptions() throws {
        var opts = try CLIOptions.parse(["--remove", "ALL"])
        opts.message = "hi"
        XCTAssertThrowsError(try opts.validateMutualExclusion()) { error in
            guard case NihilError.invalidOptions = error else {
                XCTFail("Expected NihilError.invalidOptions, got \(error)"); return
            }
        }
    }

    func testRemoveAndList_throwsInvalidOptions() throws {
        var opts = try CLIOptions.parse(["--remove", "ALL"])
        opts.list = "ALL"
        XCTAssertThrowsError(try opts.validateMutualExclusion()) { error in
            guard case NihilError.invalidOptions = error else {
                XCTFail("Expected NihilError.invalidOptions, got \(error)"); return
            }
        }
    }

    func testRemoveAlone_validateMutualExclusion_succeeds() throws {
        let opts = try CLIOptions.parse(["--remove", "ALL"])
        XCTAssertNoThrow(try opts.validateMutualExclusion())
    }

    func testListAlone_validateMutualExclusion_succeeds() throws {
        let opts = try CLIOptions.parse(["--list", "ALL"])
        XCTAssertNoThrow(try opts.validateMutualExclusion())
    }

    func testNoManagementFlags_validateMutualExclusion_succeeds() throws {
        let opts = try CLIOptions.parse(["--message", "hi", "--title", "T"])
        XCTAssertNoThrow(try opts.validateMutualExclusion())
    }
}
