import AVFoundation
import Foundation

// MARK: - Voice info

/// Metadata for an installed speech synthesis voice.
public struct VoiceInfo: Equatable, Sendable {
    public let name: String
    public let language: String
    public let quality: String
    public let identifier: String

    public init(name: String, language: String, quality: String, identifier: String) {
        self.name = name
        self.language = language
        self.quality = quality
        self.identifier = identifier
    }
}

// MARK: - Protocols (dependency injection seams for unit tests)

/// Abstraction over `AVSpeechSynthesizer` for speaking text aloud.
public protocol SpeechSynthesizerInterface: Sendable {
    func speak(text: String, voice: String?) async throws
}

/// Abstraction over `AVSpeechSynthesisVoice.speechVoices()` for listing available voices.
public protocol VoiceListerInterface: Sendable {
    func availableVoices() -> [VoiceInfo]
}

// MARK: - System implementations

/// Speaks text aloud using `AVSpeechSynthesizer`.
///
/// Uses `CheckedContinuation` to bridge the delegate-based `AVSpeechSynthesizer` API
/// to Swift concurrency. A 15-second timeout prevents hanging in no-audio environments.
public final class SystemSpeechSynthesizer: NSObject,
    SpeechSynthesizerInterface, AVSpeechSynthesizerDelegate, @unchecked Sendable
{
    private let synthesizer = AVSpeechSynthesizer()
    private var continuation: CheckedContinuation<Void, Error>?

    override public init() {
        super.init()
        synthesizer.delegate = self
    }

    public func speak(text: String, voice voiceName: String?) async throws {
        let utterance = AVSpeechUtterance(string: text)
        if let voiceName {
            if let voice = AVSpeechSynthesisVoice.speechVoices().first(where: {
                $0.name.caseInsensitiveCompare(voiceName) == .orderedSame
            }) {
                utterance.voice = voice
            } else {
                fputs("warning: voice '\(voiceName)' not found, using system default\n", stderr)
            }
        }

        try await withThrowingTaskGroup(of: Void.self) { group in
            group.addTask {
                try await withCheckedThrowingContinuation { continuation in
                    self.continuation = continuation
                    self.synthesizer.speak(utterance)
                }
            }
            group.addTask {
                try await Task.sleep(for: .seconds(15))
                throw CancellationError()
            }

            // Wait for first to finish — either speech completes or timeout fires.
            do {
                try await group.next()
            } catch is CancellationError {
                self.synthesizer.stopSpeaking(at: .immediate)
                fputs("warning: speech timed out after 15 seconds\n", stderr)
            }
            group.cancelAll()
        }
    }

    // MARK: - AVSpeechSynthesizerDelegate

    public nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didFinish utterance: AVSpeechUtterance
    ) {
        continuation?.resume()
        continuation = nil
    }

    public nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didCancel utterance: AVSpeechUtterance
    ) {
        continuation?.resume()
        continuation = nil
    }
}

/// Lists installed speech synthesis voices by wrapping `AVSpeechSynthesisVoice.speechVoices()`.
public struct SystemVoiceLister: VoiceListerInterface {
    public init() {}

    public func availableVoices() -> [VoiceInfo] {
        AVSpeechSynthesisVoice.speechVoices().map { voice in
            VoiceInfo(
                name: voice.name,
                language: voice.language,
                quality: qualityString(voice.quality),
                identifier: voice.identifier
            )
        }
    }

    private func qualityString(_ quality: AVSpeechSynthesisVoiceQuality) -> String {
        switch quality {
        case .enhanced: return "Enhanced"
        case .premium: return "Premium"
        default: return "Default"
        }
    }
}
