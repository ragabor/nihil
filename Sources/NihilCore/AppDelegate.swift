import AppKit
import UserNotifications

/// Root application delegate. Drives the two operating modes:
///
/// - **CLI mode** (`NihilMode` present): request auth, post/remove/list, then exit.
/// - **Callback mode** (`mode == nil`): nihil was re-launched by the OS because the user
///   clicked a previously delivered notification. The `NotificationDelegate` handles the
///   response and exits when done.
@MainActor
public final class AppDelegate: NSObject, NSApplicationDelegate {
    private let mode: NihilMode?
    private let notificationDelegate: NotificationDelegate
    private let poster: NotificationPoster
    private let speechSynthesizer: SpeechSynthesizerInterface
    private let voiceLister: VoiceListerInterface
    private let exitHandler: (Int32) -> Void

    public init(
        mode: NihilMode?,
        poster: NotificationPoster = NotificationPoster(),
        speechSynthesizer: SpeechSynthesizerInterface? = nil,
        voiceLister: VoiceListerInterface? = nil,
        exitHandler: @escaping (Int32) -> Void = { exit($0) }
    ) {
        self.mode = mode
        self.poster = poster
        self.speechSynthesizer = speechSynthesizer ?? SystemSpeechSynthesizer()
        self.voiceLister = voiceLister ?? SystemVoiceLister()
        self.exitHandler = exitHandler
        self.notificationDelegate = NotificationDelegate()
        super.init()
    }

    public func applicationDidFinishLaunching(_ notification: Notification) {
        Task {
            if let mode {
                await handleMode(mode)
            } else {
                // Callback mode: install the delegate to receive the didReceive callback,
                // then wait.  The delegate calls exitHandler(0) after handling the click.
                // Guard against the delegate never firing (e.g. permission revoked).
                UNUserNotificationCenter.current().delegate = notificationDelegate
                try? await Task.sleep(for: .seconds(10))
                exitHandler(0)
            }
        }
    }

    // MARK: - CLI dispatch

    /// Route the parsed mode to the appropriate subsystem, then invoke `exitHandler`.
    private func handleMode(_ mode: NihilMode) async {
        switch mode {
        case .remove(let groupID):
            await poster.remove(groupID: groupID)
            exitHandler(0)

        case .list(let groupID):
            let notifications = await poster.list(groupID: groupID)
            printList(notifications)
            exitHandler(0)

        case .voices:
            printVoices()
            exitHandler(0)

        case .post(let opts):
            guard let message = opts.message ?? readStdin() else {
                if opts.say {
                    fputs("error: --say requires a message. Use --message or pipe via stdin.\n", stderr)
                } else {
                    fputs("error: no message provided. Use --message or pipe via stdin.\n", stderr)
                }
                exitHandler(1)
                return
            }
            do {
                if opts.say {
                    let speechText = opts.sayText.flatMap({ $0.isEmpty ? nil : $0 }) ?? message
                    async let postResult: Void = poster.post(message: message, options: opts)
                    async let speechResult: Void = speakSafely(text: speechText, voice: opts.voice)
                    try await postResult
                    await speechResult
                } else {
                    try await poster.post(message: message, options: opts)
                }
            } catch NihilError.authorizationDenied {
                fputs(
                    "error: notification permission denied.\n"
                        + "Grant access: System Settings → Notifications → nihil\n",
                    stderr
                )
                exitHandler(1)
                return
            } catch {
                fputs("error: \(error)\n", stderr)
                exitHandler(1)
                return
            }
            exitHandler(0)
        }
    }

    // MARK: - Helpers

    private func readStdin() -> String? {
        guard isatty(STDIN_FILENO) == 0 else { return nil }
        let data = FileHandle.standardInput.readDataToEndOfFile()
        let raw = String(data: data, encoding: .utf8) ?? ""
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    /// Speak text aloud, catching errors so speech failure never blocks the notification.
    @Sendable
    private nonisolated func speakSafely(text: String, voice: String?) async {
        do {
            try await speechSynthesizer.speak(text: text, voice: voice)
        } catch {
            fputs("warning: speech failed: \(error)\n", stderr)
        }
    }

    private func printVoices() {
        let voices = voiceLister.availableVoices()
        print("Name\tLanguage\tQuality\tIdentifier")
        for voice in voices {
            print("\(voice.name)\t\(voice.language)\t\(voice.quality)\t\(voice.identifier)")
        }
    }

    private func printList(_ notifications: [UNNotification]) {
        print("GroupID\tTitle\tSubtitle\tMessage\tDelivered At")
        for notification in notifications {
            let content = notification.request.content
            let group = content.userInfo[CallbackExecutor.UserInfoKey.group] as? String ?? ""
            print("\(group)\t\(content.title)\t\(content.subtitle)\t\(content.body)\t\(notification.date)")
        }
    }
}
