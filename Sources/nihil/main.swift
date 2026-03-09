import AppKit
import NihilCore

// ─── Detect operating mode ─────────────────────────────────────────────────
//
// nihil has two modes:
//
//   Post mode:     invoked directly by the user (`nihil --message "..." ...`)
//   Callback mode: re-launched by the OS after the user clicks a delivered
//                  notification (no posting flags present in CommandLine.arguments)
//
// We distinguish them by checking whether any of the posting flags appear in
// the arguments. If none are present we hand control to AppDelegate and let
// the UNUserNotificationCenterDelegate handle the click response.

private let postingFlags: Set<String> = ["--message", "--remove", "--list"]
private let isCallbackMode = !CommandLine.arguments.dropFirst().contains(where: postingFlags.contains)

// ─── Parse CLI options (post mode only) ────────────────────────────────────

private func parseOptions() -> CLIOptions {
    do {
        return try CLIOptions.parse()
    }
    catch {
        fputs("\(error)\n", stderr)
        exit(1)
    }
}

let parsedOptions: CLIOptions? = isCallbackMode ? nil : parseOptions()

// ─── Launch NSApplication ───────────────────────────────────────────────────
//
// nihil is an LSUIElement app (no Dock icon, no menu bar). NSApplication.shared
// is required because UNUserNotificationCenter must run inside a proper app bundle.

let app = NSApplication.shared

// Top-level main.swift code always runs on the main thread, but Swift's concurrency
// checker doesn't know that. MainActor.assumeIsolated lets us safely call into
// @MainActor-isolated code (AppDelegate.init) without an async context.
let delegate = MainActor.assumeIsolated {
    AppDelegate(options: parsedOptions)
}
app.delegate = delegate
app.run()
