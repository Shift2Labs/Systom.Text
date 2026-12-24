import AppKit
import Foundation

/// Lightweight assertion runner (no XCTest dependency) for CI/`scripts/test.sh`.
@main
enum SystomTextLogicTests {
    static var failures = 0

    static func main() {
        testPrettyPrintJSON()
        testMinifyJSON()
        testJSONErrorCases()
        testJSONFragments()
        testClipboardEntryPreview()
        testClipboardHistoryRecord()
        testScratchpadStoreRoundTrip()
        testCheatsheetStoreRoundTrip()
        testSidebarSectionTitles()

        if failures == 0 {
            print("All tests passed.")
        } else {
            fputs("\(failures) test(s) failed.\n", stderr)
            exit(1)
        }
    }

    static func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
        if !condition() {
            failures += 1
            fputs("FAIL: \(message)\n", stderr)
        }
    }

    static func onMainActor(_ work: @escaping @MainActor () -> Void) {
        let done = DispatchSemaphore(value: 0)
        Task { @MainActor in
            work()
            done.signal()
        }
        let deadline = Date().addingTimeInterval(10)
        while done.wait(timeout: .now() + 0.05) == .timedOut {
            RunLoop.current.run(mode: .default, before: Date(timeIntervalSinceNow: 0.05))
            if Date() > deadline {
                failures += 1
                fputs("FAIL: timed out waiting for MainActor work\n", stderr)
                return
            }
        }
    }

    static func makeTempFile(name: String) -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("systom-text-test-\(UUID().uuidString)", isDirectory: true)
        try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent(name)
    }

    // MARK: - TextFormatter

    static func testPrettyPrintJSON() {
        do {
            let pretty = try TextFormatter.prettyPrintJSON(#"{"b":1,"a":2}"#)
            expect(pretty.contains("\n"), "pretty JSON has newlines")
            expect(pretty.contains("\"a\""), "pretty JSON includes a")
            expect(pretty.hasPrefix("{"), "pretty JSON starts with brace")
            // Sorted keys: a before b
            let aIndex = pretty.range(of: "\"a\"")?.lowerBound
            let bIndex = pretty.range(of: "\"b\"")?.lowerBound
            if let aIndex, let bIndex {
                expect(aIndex < bIndex, "pretty JSON sorts keys")
            } else {
                expect(false, "pretty JSON missing keys")
            }
        } catch {
            failures += 1
            fputs("FAIL: prettyPrintJSON unexpected \(error)\n", stderr)
        }
    }

    static func testMinifyJSON() {
        do {
            let input = """
            {
              "name": "Systom.Text",
              "ok": true
            }
            """
            let minified = try TextFormatter.minifyJSON(input)
            expect(!minified.contains("\n"), "minify collapses newlines")
            expect(minified.contains("\"name\""), "minify keeps name")
            expect(minified.contains("Systom.Text"), "minify keeps string value")
        } catch {
            failures += 1
            fputs("FAIL: minifyJSON unexpected \(error)\n", stderr)
        }
    }

    static func testJSONErrorCases() {
        var emptyThrown = false
        do {
            _ = try TextFormatter.prettyPrintJSON("   ")
        } catch TextFormatter.Error.emptyInput {
            emptyThrown = true
        } catch {
            failures += 1
            fputs("FAIL: empty input wrong error \(error)\n", stderr)
        }
        expect(emptyThrown, "empty input throws emptyInput")

        var invalidThrown = false
        do {
            _ = try TextFormatter.minifyJSON("{not-json")
        } catch TextFormatter.Error.invalidJSON {
            invalidThrown = true
        } catch {
            failures += 1
            fputs("FAIL: invalid JSON wrong error \(error)\n", stderr)
        }
        expect(invalidThrown, "invalid JSON throws invalidJSON")
    }

    static func testJSONFragments() {
        do {
            let number = try TextFormatter.prettyPrintJSON("42")
            expect(number.trimmingCharacters(in: .whitespacesAndNewlines) == "42", "fragment number")
            let minifiedNumber = try TextFormatter.minifyJSON("  42  ")
            expect(minifiedNumber == "42", "fragment number minifies")
            let string = try TextFormatter.prettyPrintJSON(#""hello""#)
            expect(string.trimmingCharacters(in: .whitespacesAndNewlines) == #""hello""#, "fragment string")
            let boolValue = try TextFormatter.minifyJSON("true")
            expect(boolValue == "true", "fragment bool")
            let nullValue = try TextFormatter.minifyJSON("null")
            expect(nullValue == "null", "fragment null")
            let array = try TextFormatter.minifyJSON("[1, 2, 3]")
            expect(array == "[1,2,3]" || array == "[1, 2, 3]", "fragment array minifies")
        } catch {
            failures += 1
            fputs("FAIL: JSON fragments \(error)\n", stderr)
        }
    }

    // MARK: - Clipboard

    static func testClipboardEntryPreview() {
        let short = ClipboardEntry(text: "hello")
        expect(short.preview == "hello", "short preview unchanged")

        let multiline = ClipboardEntry(text: "line1\nline2")
        expect(multiline.preview == "line1 line2", "preview collapses newlines")

        let long = ClipboardEntry(text: String(repeating: "x", count: 120))
        expect(long.preview.hasSuffix("…"), "long preview truncated")
        expect(long.preview.count == 81, "long preview is 80 chars + ellipsis")
    }

    static func testClipboardHistoryRecord() {
        onMainActor {
            let store = ClipboardHistoryStore(maxEntries: 2)
            store.record("one")
            store.record("two")
            store.record("three")
            expect(store.entries.count == 2, "history respects maxEntries")
            expect(store.entries.first?.text == "three", "newest entry first")
            store.record("three")
            expect(store.entries.count == 2, "duplicate top entry ignored")
            store.clear()
            expect(store.entries.isEmpty, "clear empties history")
        }
    }

    // MARK: - Stores

    static func testScratchpadStoreRoundTrip() {
        let url = makeTempFile(name: "scratchpads.json")
        defer {
            try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
        }

        onMainActor {
            let store = ScratchpadStore(fileURL: url)
            expect(!store.documents.isEmpty, "scratchpad seeds a starter note")
            let created = store.add(title: "API draft", body: "todo")
            expect(store.selectedID == created.id, "add selects new note")
            store.updateBody("todo\nmore", for: created.id)
            store.rename("  Draft  ", for: created.id)
            expect(store.documents.first { $0.id == created.id }?.title == "Draft", "rename trims")
            expect(
                store.documents.first { $0.id == created.id }?.body == "todo\nmore",
                "body updated"
            )

            let reloaded = ScratchpadStore(fileURL: url)
            expect(
                reloaded.documents.contains { $0.title == "Draft" && $0.body == "todo\nmore" },
                "scratchpad persists across loads"
            )
            if let id = reloaded.documents.first(where: { $0.title == "Draft" })?.id {
                reloaded.delete(id)
                expect(!reloaded.documents.contains { $0.id == id }, "delete removes note")
            }
        }
    }

    static func testCheatsheetStoreRoundTrip() {
        let url = makeTempFile(name: "cheatsheets.json")
        defer {
            try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
        }

        onMainActor {
            let store = CheatsheetStore(fileURL: url)
            expect(!store.sheets.isEmpty, "cheatsheet seeds a starter sheet")
            let sheet = store.add(title: "Shortcuts", body: "⌘⇧F format")
            store.updateBody("⌘⇧F format\n⌘⇧C copy", for: sheet.id)
            let reloaded = CheatsheetStore(fileURL: url)
            expect(
                reloaded.sheets.contains {
                    $0.title == "Shortcuts" && $0.body.contains("⌘⇧C copy")
                },
                "cheatsheet persists across loads"
            )
        }
    }

    static func testSidebarSectionTitles() {
        expect(SidebarSection.clipboard.title == "Clipboard", "clipboard title")
        expect(SidebarSection.scratchpad.title == "Scratchpad", "scratchpad title")
        expect(SidebarSection.cheatsheets.title == "Cheatsheets", "cheatsheets title")
        expect(SidebarSection.allCases.count == 3, "three sidebar sections")
    }
}
