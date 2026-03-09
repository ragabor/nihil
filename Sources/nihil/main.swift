import AppKit
import NihilCore

// ─── Detect operating mode ─────────────────────────────────────────────────
//
// nihil has three modes, distinguished by the first CLI argument:
//
//   Post mode (default): nihil [post] [--message "..." ...]
//   Remove mode:         nihil remove <groupID|ALL>
//   List mode:           nihil list <groupID|ALL>
//   Callback mode:       no arguments — macOS re-launched nihil after a notification click
//
// parseMode() returns nil for callback mode (empty args), otherwise the parsed NihilMode.

let parsedMode: NihilMode? = parseMode()

// ─── Launch NSApplication ───────────────────────────────────────────────────
//
// nihil is an LSUIElement app (no Dock icon, no menu bar). NSApplication.shared
// is required because UNUserNotificationCenter must run inside a proper app bundle.

let app = NSApplication.shared

// Top-level main.swift code always runs on the main thread, but Swift's concurrency
// checker doesn't know that. MainActor.assumeIsolated lets us safely call into
// @MainActor-isolated code (AppDelegate.init) without an async context.
let delegate = MainActor.assumeIsolated {
    AppDelegate(mode: parsedMode)
}
app.delegate = delegate
app.run()
