import Foundation
import XCTest

/// End-to-end tests that spawn the real nihil binary and assert on exit code, stdout,
/// and stderr.  These tests exercise AppDelegate dispatch and exit-code logic without
/// mocking at the Swift level.
///
/// ## Prerequisites
/// Run `make build` before executing these tests so that nihil.app exists at the
/// project root.  Most tests below do NOT require notification permission.
///
/// Run with:
///   make test-integration
final class CLIBehaviorTests: XCTestCase {
    // MARK: - Helpers

    /// Path to the nihil binary inside the built app bundle.
    private var nihilBinary: String {
        // The test bundle sits inside .build/; go up to the repo root.
        let repoRoot = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()  // CLIBehaviorTests.swift
            .deletingLastPathComponent()  // NihilIntegrationTests/
            .deletingLastPathComponent()  // Tests/
        return
            repoRoot
            .appendingPathComponent("nihil.app/Contents/MacOS/nihil")
            .path
    }

    private struct RunResult {
        let exitCode: Int32
        let stdout: String
        let stderr: String
    }

    /// Run the nihil binary with the given args.  Provides empty stdin so the binary
    /// does not block waiting for piped input.
    private func runNihil(args: [String] = [], stdinData: Data? = nil) throws -> RunResult {
        guard FileManager.default.fileExists(atPath: nihilBinary) else {
            throw XCTSkip("nihil binary not found at \(nihilBinary) — run `make build` first")
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: nihilBinary)
        process.arguments = args

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        let stdinPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe
        process.standardInput = stdinPipe

        try process.run()
        // Close stdin so the binary's isatty()==0 path reads EOF immediately.
        stdinPipe.fileHandleForWriting.closeFile()
        process.waitUntilExit()

        let stdoutData = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
        let stderrData = stderrPipe.fileHandleForReading.readDataToEndOfFile()
        return RunResult(
            exitCode: process.terminationStatus,
            stdout: String(data: stdoutData, encoding: .utf8) ?? "",
            stderr: String(data: stderrData, encoding: .utf8) ?? ""
        )
    }

    // MARK: - Tests that do NOT require notification permission

    /// When --message is omitted and stdin is empty (closed pipe), nihil should
    /// exit 1 and write the "no message" error to stderr.
    /// We pass --title to ensure parseMode() enters post mode (not callback mode).
    func testNoMessage_emptyStdin_exits1() throws {
        let result = try runNihil(args: ["--title", "Test"])
        XCTAssertEqual(result.exitCode, 1, "expected exit 1, got \(result.exitCode)")
        XCTAssertTrue(
            result.stderr.contains("no message provided"),
            "expected 'no message provided' in stderr, got: \(result.stderr)"
        )
    }

    /// `nihil remove ALL` should exit 0 (removing from an empty delivered list is a no-op).
    func testRemoveALL_exits0() throws {
        let result = try runNihil(args: ["remove", "ALL"])
        XCTAssertEqual(result.exitCode, 0, "expected exit 0, got \(result.exitCode)")
    }

    /// `nihil list ALL` should exit 0 and print a header line.
    func testListALL_exits0_printsHeader() throws {
        let result = try runNihil(args: ["list", "ALL"])
        XCTAssertEqual(result.exitCode, 0, "expected exit 0, got \(result.exitCode)")
        XCTAssertTrue(
            result.stdout.contains("GroupID"),
            "expected header line containing 'GroupID' in stdout, got: \(result.stdout)"
        )
    }
}
