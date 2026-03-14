import XCTest

@testable import NihilCore

// MARK: - Mocks

final class MockSpeechSynthesizer: SpeechSynthesizerInterface, @unchecked Sendable {
    var speakCalls: [(text: String, voice: String?)] = []
    var shouldThrow: Error?

    func speak(text: String, voice: String?) async throws {
        if let error = shouldThrow { throw error }
        speakCalls.append((text: text, voice: voice))
    }
}

final class MockVoiceLister: VoiceListerInterface, @unchecked Sendable {
    var stubbedVoices: [VoiceInfo] = [
        VoiceInfo(
            name: "Samantha", language: "en-US", quality: "Enhanced",
            identifier: "com.apple.voice.enhanced.en-US.samantha"),
        VoiceInfo(
            name: "Daniel", language: "en-GB", quality: "Default",
            identifier: "com.apple.voice.compact.en-GB.daniel"),
    ]

    func availableVoices() -> [VoiceInfo] {
        stubbedVoices
    }
}

// MARK: - VoiceInfo tests

final class VoiceInfoTests: XCTestCase {
    func testVoiceInfo_equatable() {
        let voice1 = VoiceInfo(name: "Samantha", language: "en-US", quality: "Enhanced", identifier: "id1")
        let voice2 = VoiceInfo(name: "Samantha", language: "en-US", quality: "Enhanced", identifier: "id1")
        XCTAssertEqual(voice1, voice2)
    }

    func testVoiceInfo_notEqual_differentName() {
        let voice1 = VoiceInfo(name: "Samantha", language: "en-US", quality: "Enhanced", identifier: "id1")
        let voice2 = VoiceInfo(name: "Daniel", language: "en-US", quality: "Enhanced", identifier: "id1")
        XCTAssertNotEqual(voice1, voice2)
    }
}
