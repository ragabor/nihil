import AppKit
import XCTest

@testable import NihilCore

// MARK: - AppDelegateTests

/// Unit tests for AppDelegate.handleMode() routing and exit-code behaviour.
///
/// AppDelegate is @MainActor and spawns a Task inside applicationDidFinishLaunching.
/// Each test creates an AppDelegate with a MockNotificationCenter and a captured exitHandler,
/// then triggers the launch callback and waits for the async task to fire exitHandler.
final class AppDelegateTests: XCTestCase {
    // swiftlint:disable implicitly_unwrapped_optional
    var mock: MockNotificationCenter!
    var mockSpeech: MockSpeechSynthesizer!
    var mockVoiceLister: MockVoiceLister!
    // swiftlint:enable implicitly_unwrapped_optional
    var recordedExitCode: Int32?

    override func setUp() {
        super.setUp()
        mock = MockNotificationCenter()
        mockSpeech = MockSpeechSynthesizer()
        mockVoiceLister = MockVoiceLister()
        recordedExitCode = nil
    }

    // MARK: - Helpers

    /// Build an AppDelegate wired to mock dependencies and a code-capturing exit handler.
    @MainActor
    private func makeDelegate(mode: NihilMode) -> AppDelegate {
        AppDelegate(
            mode: mode,
            poster: NotificationPoster(center: mock),
            speechSynthesizer: mockSpeech,
            voiceLister: mockVoiceLister,
            exitHandler: { [weak self] code in self?.recordedExitCode = code }
        )
    }

    /// Fire applicationDidFinishLaunching and wait up to `timeout` seconds for exitHandler.
    @MainActor
    private func launch(_ delegate: AppDelegate, timeout: TimeInterval = 2) async {
        delegate.applicationDidFinishLaunching(
            Notification(name: NSApplication.didFinishLaunchingNotification))
        let deadline = Date().addingTimeInterval(timeout)
        while recordedExitCode == nil, Date() < deadline {
            try? await Task.sleep(for: .milliseconds(50))
        }
    }

    // MARK: - .post success

    func testPost_success_exits0() async throws {
        let opts = try PostOptions.parse(["--message", "hello"])
        let delegate = await makeDelegate(mode: .post(opts))
        await launch(delegate)
        XCTAssertEqual(recordedExitCode, 0)
    }

    func testPost_success_callsPosterPost() async throws {
        let opts = try PostOptions.parse(["--message", "hello"])
        let delegate = await makeDelegate(mode: .post(opts))
        await launch(delegate)
        XCTAssertEqual(mock.addedRequests.count, 1)
    }

    // MARK: - .post auth denied

    func testPost_authDenied_exits1() async throws {
        mock.authResult = false
        let opts = try PostOptions.parse(["--message", "hello"])
        let delegate = await makeDelegate(mode: .post(opts))
        await launch(delegate)
        XCTAssertEqual(recordedExitCode, 1)
    }

    func testPost_authDenied_doesNotAddRequest() async throws {
        mock.authResult = false
        let opts = try PostOptions.parse(["--message", "hello"])
        let delegate = await makeDelegate(mode: .post(opts))
        await launch(delegate)
        XCTAssertTrue(mock.addedRequests.isEmpty)
    }

    // MARK: - .post other error

    func testPost_otherError_exits1() async throws {
        mock.authError = NSError(domain: "test", code: 99)
        let opts = try PostOptions.parse(["--message", "hello"])
        let delegate = await makeDelegate(mode: .post(opts))
        await launch(delegate)
        XCTAssertEqual(recordedExitCode, 1)
    }

    // MARK: - .remove

    func testRemove_exits0() async {
        let delegate = await makeDelegate(mode: .remove("my-group"))
        await launch(delegate)
        XCTAssertEqual(recordedExitCode, 0)
    }

    func testRemove_callsPosterRemove() async {
        let delegate = await makeDelegate(mode: .remove("my-group"))
        await launch(delegate)
        XCTAssertEqual(mock.removedIdentifiers, [["my-group"]])
    }

    // MARK: - .list

    func testList_exits0() async {
        let delegate = await makeDelegate(mode: .list("ALL"))
        await launch(delegate)
        XCTAssertEqual(recordedExitCode, 0)
    }

    // MARK: - .voices

    func testVoices_exits0() async {
        let delegate = await makeDelegate(mode: .voices)
        await launch(delegate)
        XCTAssertEqual(recordedExitCode, 0)
    }

    // MARK: - Speech (.post with --say)

    func testPost_withSay_callsSpeakWithMessage() async throws {
        let opts = try PostOptions.parse(["--message", "hello", "--say"])
        let delegate = await makeDelegate(mode: .post(opts))
        await launch(delegate)
        XCTAssertEqual(mockSpeech.speakCalls.count, 1)
        XCTAssertEqual(mockSpeech.speakCalls.first?.text, "hello")
        XCTAssertNil(mockSpeech.speakCalls.first?.voice)
    }

    func testPost_withSayText_callsSpeakWithOverrideText() async throws {
        let opts = try PostOptions.parse([
            "--message", "hello", "--say", "--say-text", "override",
        ])
        let delegate = await makeDelegate(mode: .post(opts))
        await launch(delegate)
        XCTAssertEqual(mockSpeech.speakCalls.first?.text, "override")
    }

    func testPost_withSayAndVoice_passesVoice() async throws {
        let opts = try PostOptions.parse([
            "--message", "hello", "--say", "--voice", "Samantha",
        ])
        let delegate = await makeDelegate(mode: .post(opts))
        await launch(delegate)
        XCTAssertEqual(mockSpeech.speakCalls.first?.voice, "Samantha")
    }

    func testPost_withoutSay_doesNotCallSpeak() async throws {
        let opts = try PostOptions.parse(["--message", "hello"])
        let delegate = await makeDelegate(mode: .post(opts))
        await launch(delegate)
        XCTAssertTrue(mockSpeech.speakCalls.isEmpty)
    }

    func testPost_withSayButNoMessage_exits1() async throws {
        let opts = try PostOptions.parse(["--say"])
        let delegate = await makeDelegate(mode: .post(opts))
        await launch(delegate)
        XCTAssertEqual(recordedExitCode, 1)
    }

    func testPost_speechFailure_stillExits0() async throws {
        mockSpeech.shouldThrow = NSError(domain: "speech", code: 1)
        let opts = try PostOptions.parse(["--message", "hello", "--say"])
        let delegate = await makeDelegate(mode: .post(opts))
        await launch(delegate)
        XCTAssertEqual(recordedExitCode, 0)
    }

    func testPost_withEmptySayText_speaksMessageBody() async throws {
        let opts = try PostOptions.parse([
            "--message", "hello", "--say", "--say-text", "",
        ])
        let delegate = await makeDelegate(mode: .post(opts))
        await launch(delegate)
        XCTAssertEqual(mockSpeech.speakCalls.first?.text, "hello")
    }

    func testPost_voiceWithoutSay_doesNotCallSpeak() async throws {
        let opts = try PostOptions.parse(["--message", "hello", "--voice", "Daniel"])
        let delegate = await makeDelegate(mode: .post(opts))
        await launch(delegate)
        XCTAssertTrue(mockSpeech.speakCalls.isEmpty)
    }
}
