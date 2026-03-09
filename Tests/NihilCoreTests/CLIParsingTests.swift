import XCTest

@testable import NihilCore

final class CLIParsingTests: XCTestCase {
    // MARK: - Defaults
    // Use parse([]) rather than CLIOptions() — property wrappers are unreadable
    // on a raw-initialized ParsableArguments instance (no parsing has occurred).

    func testDefaultTitle_isTerminal() throws {
        let opts = try CLIOptions.parse([])
        XCTAssertEqual(opts.title, "Terminal")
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
}
