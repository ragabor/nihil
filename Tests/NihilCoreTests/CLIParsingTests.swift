import XCTest

@testable import NihilCore

final class CLIParsingTests: XCTestCase {
    // MARK: - Defaults
    // Use parse([]) rather than PostOptions() — property wrappers are unreadable
    // on a raw-initialized ParsableArguments instance (no parsing has occurred).

    func testDefaultTitle_isNil() throws {
        let opts = try PostOptions.parse([])
        XCTAssertNil(opts.title)
    }

    func testDefaultMessage_isNil() throws {
        let opts = try PostOptions.parse([])
        XCTAssertNil(opts.message)
    }

    func testDefaultSubtitle_isNil() throws {
        let opts = try PostOptions.parse([])
        XCTAssertNil(opts.subtitle)
    }

    func testDefaultSound_isNil() throws {
        let opts = try PostOptions.parse([])
        XCTAssertNil(opts.sound)
    }

    func testDefaultGroup_isNil() throws {
        let opts = try PostOptions.parse([])
        XCTAssertNil(opts.group)
    }

    func testDefaultIgnoreDnD_isFalse() throws {
        let opts = try PostOptions.parse([])
        XCTAssertFalse(opts.ignoreDnD)
    }

    func testDefaultActions_isEmpty() throws {
        let opts = try PostOptions.parse([])
        XCTAssertTrue(opts.actions.isEmpty)
    }

    // MARK: - Parsing from argument arrays

    func testMessage_isParsed() throws {
        let opts = try PostOptions.parse(["--message", "Hello, world!"])
        XCTAssertEqual(opts.message, "Hello, world!")
    }

    func testTitle_isParsed() throws {
        let opts = try PostOptions.parse(["--message", "x", "--title", "My App"])
        XCTAssertEqual(opts.title, "My App")
    }

    func testSubtitle_isParsed() throws {
        let opts = try PostOptions.parse(["--message", "x", "--subtitle", "Sub"])
        XCTAssertEqual(opts.subtitle, "Sub")
    }

    func testSound_isParsed() throws {
        let opts = try PostOptions.parse(["--message", "x", "--sound", "default"])
        XCTAssertEqual(opts.sound, "default")
    }

    func testGroup_isParsed() throws {
        let opts = try PostOptions.parse(["--message", "x", "--group", "ci-build"])
        XCTAssertEqual(opts.group, "ci-build")
    }

    func testIgnoreDnD_isParsed() throws {
        let opts = try PostOptions.parse(["--message", "x", "--ignore-dnd"])
        XCTAssertTrue(opts.ignoreDnD)
    }

    func testOpen_isParsed() throws {
        let opts = try PostOptions.parse(["--message", "x", "--open", "https://example.com"])
        XCTAssertEqual(opts.open, "https://example.com")
    }

    func testExecute_isParsed() throws {
        let opts = try PostOptions.parse(["--message", "x", "--execute", "make test"])
        XCTAssertEqual(opts.execute, "make test")
    }

    func testActivate_isParsed() throws {
        let opts = try PostOptions.parse(["--message", "x", "--activate", "com.apple.Terminal"])
        XCTAssertEqual(opts.activate, "com.apple.Terminal")
    }

    func testMultipleActions_areParsed() throws {
        let opts = try PostOptions.parse([
            "--message", "x",
            "--action", "label=Open,type=open,value=https://example.com",
            "--action", "label=Run,type=execute,value=make test",
        ])
        XCTAssertEqual(opts.actions.count, 2)
    }

    func testRemove_isParsed() throws {
        let opts = try RemoveOptions.parse(["my-group"])
        XCTAssertEqual(opts.groupID, "my-group")
    }

    func testList_isParsed() throws {
        let opts = try ListOptions.parse(["ALL"])
        XCTAssertEqual(opts.groupID, "ALL")
    }

    // MARK: - parseMode dispatch

    func testParseMode_noArgs_returnsNil() {
        XCTAssertNil(parseMode([]))
    }

    func testParseMode_postDefault_returnsPost() {
        let mode = parseMode(["--message", "hi"])
        guard case .post(let opts) = mode else {
            XCTFail("Expected .post, got \(String(describing: mode))")
            return
        }
        XCTAssertEqual(opts.message, "hi")
    }

    func testParseMode_explicitPost_returnsPost() {
        let mode = parseMode(["post", "--message", "hi"])
        guard case .post(let opts) = mode else {
            XCTFail("Expected .post, got \(String(describing: mode))")
            return
        }
        XCTAssertEqual(opts.message, "hi")
    }

    func testParseMode_remove_returnsRemove() {
        let mode = parseMode(["remove", "ALL"])
        guard case .remove(let groupID) = mode else {
            XCTFail("Expected .remove, got \(String(describing: mode))")
            return
        }
        XCTAssertEqual(groupID, "ALL")
    }

    func testParseMode_list_returnsList() {
        let mode = parseMode(["list", "g1"])
        guard case .list(let groupID) = mode else {
            XCTFail("Expected .list, got \(String(describing: mode))")
            return
        }
        XCTAssertEqual(groupID, "g1")
    }

    // MARK: - Speech options defaults

    func testDefaultSay_isFalse() throws {
        let opts = try PostOptions.parse([])
        XCTAssertFalse(opts.say)
    }

    func testDefaultSayText_isNil() throws {
        let opts = try PostOptions.parse([])
        XCTAssertNil(opts.sayText)
    }

    func testDefaultVoice_isNil() throws {
        let opts = try PostOptions.parse([])
        XCTAssertNil(opts.voice)
    }

    // MARK: - Speech options parsing

    func testSay_isParsed() throws {
        let opts = try PostOptions.parse(["--message", "x", "--say"])
        XCTAssertTrue(opts.say)
    }

    func testSayText_isParsed() throws {
        let opts = try PostOptions.parse(["--message", "x", "--say", "--say-text", "override"])
        XCTAssertEqual(opts.sayText, "override")
    }

    func testVoice_isParsed() throws {
        let opts = try PostOptions.parse(["--message", "x", "--say", "--voice", "Samantha"])
        XCTAssertEqual(opts.voice, "Samantha")
    }

    // MARK: - voices subcommand

    func testParseMode_voices_returnsVoices() {
        let mode = parseMode(["voices"])
        guard case .voices = mode else {
            XCTFail("Expected .voices, got \(String(describing: mode))")
            return
        }
    }
}
