#if canImport(SystomSyntax)
import SystomSyntax
#endif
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
        testTransformCatalog()
        testBase64AndURL()
        testJWTDecode()
        testLineTransforms()
        testCaseTransforms()
        testAutoFormat()
        testContentDetector()
        testClipboardPrivacy()
        testClipboardEntryPreview()
        testClipboardHistoryRecord()
        testClipboardPersistence()
        testClipboardEditorSyncNoHistorySpam()
        testClipboardPromoteFromHistory()
        testHistoryTrayHoverTriggerScope()
        testHistoryTrayHitTesting()
        testHistoryTrayAnchorModeAndPersistence()
        testScratchpadStoreRoundTrip()
        testScratchpadReopenClosed()
        testCheatsheetStoreRoundTrip()
        testCheatsheetStarters()
        testDiffEngine()
        testMarkdownParser()
        testTextStats()
        testSidebarSectionTitles()
        testFuzzyTransformSearch()
        testSystomSyntaxIntegration()
        testShellOneLinerFormatAndCompactRoundTrip()
        testUnrecognizedFormatDiagnostic()
        testExternalFormatterPersistenceAndExecution()
        testBuiltinJSFormatterHandlesArrowsAndStrings()
        testScratchpadLanguageOverridePersistence()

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

    static func makeTempDir() -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("systom-text-test-\(UUID().uuidString)", isDirectory: true)
        try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static func makeTempFile(name: String) -> URL {
        makeTempDir().appendingPathComponent(name)
    }

    /// Build a JWT from parts so Gitleaks never sees a literal token fixture.
    static func makeTestJWT(payloadJSON: String) -> String {
        let header = #"{"alg":"none","typ":"JWT"}"#
        let headerPart = ContentDetector.base64URLEncode(Data(header.utf8))
        let payloadPart = ContentDetector.base64URLEncode(Data(payloadJSON.utf8))
        let signaturePart = ContentDetector.base64URLEncode(Data("sig".utf8))
        return "\(headerPart).\(payloadPart).\(signaturePart)"
    }

    // MARK: - TextFormatter / JSON

    static func testPrettyPrintJSON() {
        do {
            let pretty = try TextFormatter.prettyPrintJSON(#"{"b":1,"a":2}"#)
            expect(pretty.contains("\n"), "pretty JSON has newlines")
            expect(pretty.contains("\"a\""), "pretty JSON includes a")
            expect(pretty.hasPrefix("{"), "pretty JSON starts with brace")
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

    // MARK: - Transforms

    static func testTransformCatalog() {
        expect(TextTransformID.allCases.count >= 30, "transform catalog size")
        do {
            let escaped = try TextTransformEngine.apply(.jsonEscape, to: #"say "hi""#).output
            expect(escaped.contains("\\\""), "json escape quotes")
            let unescaped = try TextTransformEngine.apply(.jsonUnescape, to: escaped).output
            expect(unescaped == #"say "hi""#, "json unescape round-trip")
            let validated = try TextTransformEngine.apply(.jsonValidate, to: #"{"ok":true}"#)
            expect(validated.message == "Valid JSON", "json validate message")
        } catch {
            failures += 1
            fputs("FAIL: transform catalog \(error)\n", stderr)
        }
    }

    static func testBase64AndURL() {
        do {
            let encoded = try TextTransformEngine.apply(.base64Encode, to: "Systom").output
            expect(encoded == "U3lzdG9t", "base64 encode")
            let decoded = try TextTransformEngine.apply(.base64Decode, to: encoded).output
            expect(decoded == "Systom", "base64 decode")
            let urlEncoded = try TextTransformEngine.apply(.urlEncode, to: "a b").output
            expect(urlEncoded.contains("%20") || urlEncoded.contains("+"), "url encode space")
            let urlDecoded = try TextTransformEngine.apply(.urlDecode, to: "a%20b").output
            expect(urlDecoded == "a b", "url decode")
        } catch {
            failures += 1
            fputs("FAIL: base64/url \(error)\n", stderr)
        }

        var badBase64 = false
        do {
            _ = try TextTransformEngine.apply(.base64Decode, to: "@@@")
        } catch TextTransformError.invalidBase64 {
            badBase64 = true
        } catch {
            failures += 1
            fputs("FAIL: bad base64 wrong error \(error)\n", stderr)
        }
        expect(badBase64, "invalid base64 throws")
    }

    static func testJWTDecode() {
        let jwt = makeTestJWT(payloadJSON: #"{"sub":"dev","exp":1893456000,"iat":1609459200}"#)
        do {
            let result = try TextTransformEngine.apply(.jwtDecode, to: jwt)
            expect(result.output.contains("\"alg\""), "jwt header present")
            expect(result.output.contains("\"sub\""), "jwt payload present")
            expect(result.output.contains("exp:"), "jwt exp note")
            expect(result.output.contains("iat:"), "jwt iat note")
        } catch {
            failures += 1
            fputs("FAIL: jwt decode \(error)\n", stderr)
        }

        var malformed = false
        do {
            _ = try TextTransformEngine.apply(.jwtDecode, to: "not.a.jwt.token.extra")
        } catch TextTransformError.invalidJWT {
            malformed = true
        } catch {
            failures += 1
            fputs("FAIL: malformed jwt wrong error \(error)\n", stderr)
        }
        expect(malformed, "malformed jwt throws")
    }

    static func testLineTransforms() {
        do {
            let sorted = try TextTransformEngine.apply(.sortLinesAsc, to: "b\na\nc").output
            expect(sorted == "a\nb\nc", "sort asc")
            let desc = try TextTransformEngine.apply(.sortLinesDesc, to: "a\nc\nb").output
            expect(desc == "c\nb\na", "sort desc")
            let deduped = try TextTransformEngine.apply(.dedupeLines, to: "a\nb\na\nc").output
            expect(deduped == "a\nb\nc", "dedupe preserves order")
            let trimmed = try TextTransformEngine.apply(.trimWhitespace, to: "  a  \n b ").output
            expect(trimmed == "a\nb", "trim whitespace")
            let noBlank = try TextTransformEngine.apply(.removeBlankLines, to: "a\n\nb\n \n").output
            expect(noBlank == "a\nb", "remove blank lines")
            let numbered = try TextTransformEngine.apply(.numberLines, to: "a\nb").output
            expect(numbered.contains("1"), "number lines")
            let joined = try TextTransformEngine.apply(.joinComma, to: "a\nb\nc").output
            expect(joined == "a, b, c", "join comma")
            let split = try TextTransformEngine.apply(.splitComma, to: "a, b, c").output
            expect(split == "a\nb\nc", "split comma")
        } catch {
            failures += 1
            fputs("FAIL: line transforms \(error)\n", stderr)
        }
    }

    static func testCaseTransforms() {
        do {
            let camel = try TextTransformEngine.apply(.camelCase, to: "hello_world").output
            expect(camel == "helloWorld", "camelCase")
            let snake = try TextTransformEngine.apply(.snakeCase, to: "HelloWorld").output
            expect(snake == "hello_world", "snake_case")
            let kebab = try TextTransformEngine.apply(.kebabCase, to: "Hello World").output
            expect(kebab == "hello-world", "kebab-case")
            let upper = try TextTransformEngine.apply(.upperCase, to: "Ab").output
            expect(upper == "AB", "upper")
            let lower = try TextTransformEngine.apply(.lowerCase, to: "Ab").output
            expect(lower == "ab", "lower")
            let title = try TextTransformEngine.apply(.titleCase, to: "hello world").output
            expect(title == "Hello World", "title")
            let hash = try TextTransformEngine.apply(.sha256, to: "x").output
            expect(hash.count == 64, "sha256 length")
        } catch {
            failures += 1
            fputs("FAIL: case transforms \(error)\n", stderr)
        }
    }

    static func testAutoFormat() {
        do {
            let json = try TextTransformEngine.apply(.autoFormat, to: #"{"z":1,"a":2}"#).output
            expect(json.contains("\n"), "auto format json")
            let xml = try TextTransformEngine.apply(.autoFormat, to: "<root><a/></root>").output
            expect(xml.contains("\n") || xml.contains("<root>"), "auto format xml")
            let jwt = makeTestJWT(payloadJSON: #"{"sub":"x"}"#)
            let decoded = try TextTransformEngine.apply(.autoFormat, to: jwt).output
            expect(decoded.contains("Header") || decoded.contains("alg"), "auto format jwt")
        } catch {
            failures += 1
            fputs("FAIL: auto format \(error)\n", stderr)
        }
    }

    static func testContentDetector() {
        expect(ContentDetector.detect(#"{"a":1}"#) == .json, "detect json")
        expect(ContentDetector.detect("<note>hi</note>") == .xml, "detect xml")
        expect(ContentDetector.detect("https://example.com/path") == .url, "detect url")
        expect(ContentDetector.detect("SELECT * FROM users") == .sql, "detect sql")
        expect(ContentDetector.detect("# Title\n\n- item") == .markdown, "detect markdown")
        expect(ContentDetector.detect("---\nname: Systom\nversion: 1") == .yaml, "detect yaml")
        let jwt = makeTestJWT(payloadJSON: #"{"sub":"x"}"#)
        expect(ContentDetector.detect(jwt) == .jwt, "detect jwt")
        expect(ContentDetector.detect("just text") == .plainText, "detect plain")
    }

    static func testClipboardPrivacy() {
        expect(
            ClipboardPrivacy.shouldIgnore(types: [ClipboardPrivacy.concealedType]),
            "concealed ignored"
        )
        expect(
            ClipboardPrivacy.shouldIgnore(types: [ClipboardPrivacy.transientType]),
            "transient ignored"
        )
        expect(
            ClipboardPrivacy.shouldIgnore(types: [ClipboardPrivacy.autoGeneratedType]),
            "autogenerated ignored"
        )
        expect(
            !ClipboardPrivacy.shouldIgnore(types: ["public.utf8-plain-text"]),
            "normal types kept"
        )
        expect(
            ClipboardPrivacy.shouldIgnore(
                sourceBundleID: "com.1password.1password",
                ignoredBundleIDs: ClipboardPrivacy.defaultIgnoredBundleIDs
            ),
            "1password ignored"
        )
        expect(
            !ClipboardPrivacy.shouldIgnore(
                sourceBundleID: "com.apple.Terminal",
                ignoredBundleIDs: ClipboardPrivacy.defaultIgnoredBundleIDs
            ),
            "terminal allowed"
        )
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
        let url = makeTempFile(name: "clipboard-history.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        onMainActor {
            let store = ClipboardHistoryStore(fileURL: url, maxEntries: 2)
            store.record("one")
            store.record("two")
            store.record("three")
            expect(store.entries.count == 2, "history respects maxEntries")
            expect(store.entries.first?.text == "three", "newest entry first")
            store.record("three")
            expect(store.entries.count == 2, "duplicate top entry ignored")
            store.record("keep", isPinned: true)
            store.record("a")
            store.record("b")
            store.record("c")
            expect(store.entries.contains(where: { $0.isPinned && $0.text == "keep" }), "pinned retained")
            expect(
                store.wouldIgnore(
                    types: [ClipboardPrivacy.concealedType],
                    sourceBundleID: nil
                ),
                "store respects concealed types"
            )
            store.clear()
            expect(store.entries.isEmpty, "clear empties history")
        }
    }

    static func testClipboardPersistence() {
        let url = makeTempFile(name: "clipboard-history.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        onMainActor {
            let store = ClipboardHistoryStore(fileURL: url, maxEntries: 50)
            store.record("persist-me", sourceAppName: "Terminal")
            store.togglePin(store.entries[0].id)
            store.save()

            let reloaded = ClipboardHistoryStore(fileURL: url)
            expect(
                reloaded.entries.contains { $0.text == "persist-me" && $0.isPinned },
                "clipboard persists pin + text"
            )
        }
    }

    static func testClipboardEditorSyncNoHistorySpam() {
        let url = makeTempFile(name: "clipboard-history-edit.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        onMainActor {
            let store = ClipboardHistoryStore(fileURL: url, maxEntries: 50, editSyncDelay: 0)
            store.record("hello")
            expect(store.entries.count == 1, "seeded one history entry")
            expect(store.currentText == "hello", "current starts as recorded text")

            store.updateCurrentTextFromEditor("hello!")
            store.updateCurrentTextFromEditor("hello!!")
            store.updateCurrentTextFromEditor("hello world")
            store.flushPendingEditSync()

            expect(store.entries.count == 1, "keystroke edits do not spam history")
            expect(
                store.entries.first?.text == "hello world",
                "latest history entry updated in place"
            )
            expect(store.currentText == "hello world", "current text reflects editor")
            expect(
                NSPasteboard.general.string(forType: .string) == "hello world",
                "debounced edit sync writes pasteboard"
            )

            store.replaceCurrentText("{\"a\":1}")
            expect(store.entries.count == 1, "replaceCurrentText still revises in place")
            expect(store.currentText == "{\"a\":1}", "replace updates current")
            expect(
                NSPasteboard.general.string(forType: .string) == "{\"a\":1}",
                "replace writes pasteboard immediately"
            )
        }
    }

    static func testClipboardPromoteFromHistory() {
        let url = makeTempFile(name: "clipboard-history-promote.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        onMainActor {
            let store = ClipboardHistoryStore(fileURL: url, maxEntries: 50, editSyncDelay: 0)
            store.record("alpha", at: Date().addingTimeInterval(-10))
            store.record("beta", at: Date())
            expect(store.currentText == "beta", "newest record is current")

            guard let alphaID = store.entries.first(where: { $0.text == "alpha" })?.id else {
                expect(false, "alpha entry exists")
                return
            }
            let countBeforePromote = store.entries.count
            expect(store.promoteFromHistory(alphaID), "promote returns true")
            expect(store.currentText == "alpha", "promote sets current clipboard")
            expect(
                NSPasteboard.general.string(forType: .string) == "alpha",
                "promote writes pasteboard"
            )
            expect(
                store.entries.count == countBeforePromote,
                "promote does not insert a duplicate history row"
            )
            expect(
                store.entries.contains { $0.id == alphaID && $0.text == "alpha" },
                "original history snapshot remains"
            )

            store.updateCurrentTextFromEditor("alpha-edited")
            store.flushPendingEditSync()
            expect(store.currentText == "alpha-edited", "post-promote edit updates current")
            expect(
                store.entries.contains { $0.id == alphaID && $0.text == "alpha" },
                "editing after promoting an older item leaves that snapshot intact"
            )
            expect(
                store.entries.contains { $0.text == "alpha-edited" },
                "post-promote edit creates/updates an active entry"
            )
            expect(
                NSPasteboard.general.string(forType: .string) == "alpha-edited",
                "post-promote edit syncs pasteboard"
            )
        }
    }

    // MARK: - History tray hover / hit-test / anchor

    static func testHistoryTrayHoverTriggerScope() {
        let size = CGSize(width: 900, height: 600)
        let collapsed = ClipboardHistoryTrayModel.LayoutMetrics(
            containerSize: size,
            isAnchored: false,
            isTrayExpanded: false,
            hasPreview: false
        )

        let midPanel = CGPoint(x: 450, y: 300)
        let nearRightButNotPill = CGPoint(x: size.width - 40, y: 300)
        let pillPoint = CGPoint(x: size.width - 4, y: 300)

        expect(
            ClipboardHistoryTrayModel.region(at: midPanel, metrics: collapsed) == .mainWorkspace,
            "mid-panel maps to main workspace"
        )
        expect(
            !ClipboardHistoryTrayModel.shouldOpenFromHover(of: .mainWorkspace, isAnchored: false),
            "main workspace must not open the tray on hover"
        )
        expect(
            ClipboardHistoryTrayModel.region(at: nearRightButNotPill, metrics: collapsed) == .mainWorkspace,
            "points left of the pill strip stay main workspace"
        )
        expect(
            !ClipboardHistoryTrayModel.shouldOpenFromHover(
                of: ClipboardHistoryTrayModel.region(at: nearRightButNotPill, metrics: collapsed),
                isAnchored: false
            ),
            "near-right main panel coordinates do not open the tray"
        )
        expect(
            ClipboardHistoryTrayModel.region(at: pillPoint, metrics: collapsed) == .historyPill,
            "trailing edge strip is the History pill"
        )
        expect(
            ClipboardHistoryTrayModel.shouldOpenFromHover(of: .historyPill, isAnchored: false),
            "only the History pill opens the tray on hover"
        )
        expect(
            !ClipboardHistoryTrayModel.shouldOpenFromHover(of: .historyPill, isAnchored: true),
            "anchored mode does not use hover-to-open"
        )

        // Keep-open rules once revealed.
        expect(
            ClipboardHistoryTrayModel.shouldKeepExpanded(
                pointerOverPill: false,
                pointerOverTray: true,
                pointerOverPreview: false,
                searchFieldFocused: false,
                isAnchored: false
            ),
            "tray stays open while pointer is over the tray"
        )
        expect(
            ClipboardHistoryTrayModel.shouldKeepExpanded(
                pointerOverPill: false,
                pointerOverTray: false,
                pointerOverPreview: true,
                searchFieldFocused: false,
                isAnchored: false
            ),
            "tray stays open while pointer is over the preview"
        )
        expect(
            ClipboardHistoryTrayModel.shouldKeepExpanded(
                pointerOverPill: false,
                pointerOverTray: false,
                pointerOverPreview: false,
                searchFieldFocused: true,
                isAnchored: false
            ),
            "tray stays open while search field is focused"
        )
        expect(
            !ClipboardHistoryTrayModel.shouldKeepExpanded(
                pointerOverPill: false,
                pointerOverTray: false,
                pointerOverPreview: false,
                searchFieldFocused: false,
                isAnchored: false
            ),
            "tray hides after leaving pill/tray/preview without search focus"
        )
    }

    static func testHistoryTrayHitTesting() {
        let size = CGSize(width: 900, height: 600)
        let expanded = ClipboardHistoryTrayModel.LayoutMetrics(
            containerSize: size,
            isAnchored: false,
            isTrayExpanded: true,
            hasPreview: true
        )
        let collapsed = ClipboardHistoryTrayModel.LayoutMetrics(
            containerSize: size,
            isAnchored: false,
            isTrayExpanded: false,
            hasPreview: false
        )

        expect(
            !ClipboardHistoryTrayModel.mainWorkspaceAllowsHitTesting(
                isAnchored: false,
                isTrayExpanded: true
            ),
            "overlay tray disables main editor hit-testing so AppKit cannot steal clicks"
        )
        expect(
            ClipboardHistoryTrayModel.mainWorkspaceAllowsHitTesting(
                isAnchored: false,
                isTrayExpanded: false
            ),
            "collapsed hover mode keeps the main editor interactive"
        )
        expect(
            ClipboardHistoryTrayModel.mainWorkspaceAllowsHitTesting(
                isAnchored: true,
                isTrayExpanded: true
            ),
            "docked/anchored mode keeps the main editor interactive"
        )

        expect(
            ClipboardHistoryTrayModel.trayControlsAreHitTestable(isTrayVisible: true),
            "visible tray controls are hit-testable"
        )
        expect(
            !ClipboardHistoryTrayModel.trayControlsAreHitTestable(isTrayVisible: false),
            "hidden tray controls are not hit-testable"
        )
        expect(
            ClipboardHistoryTrayModel.pillAllowsHitTesting(isAnchored: false, isTrayExpanded: false),
            "collapsed hover mode lets the pill receive pointer events"
        )
        expect(
            !ClipboardHistoryTrayModel.pillAllowsHitTesting(isAnchored: false, isTrayExpanded: true),
            "expanded overlay yields the trailing strip to the tray for clicks"
        )
        expect(
            !ClipboardHistoryTrayModel.pillAllowsHitTesting(isAnchored: true, isTrayExpanded: true),
            "anchored mode does not hit-test the hover pill"
        )

        let tray = ClipboardHistoryTrayModel.trayFrame(
            containerWidth: size.width,
            containerHeight: size.height
        )
        let searchFrame = CGRect(x: tray.minX + 12, y: 44, width: tray.width - 24, height: 24)
        let rowFrame = CGRect(x: tray.minX, y: 90, width: tray.width, height: 56)
        let clearFrame = CGRect(x: tray.minX + 10, y: tray.maxY - 40, width: 120, height: 28)
        let frames: [ClipboardHistoryTrayModel.TrayControl: CGRect] = [
            .searchField: searchFrame,
            .historyRow: rowFrame,
            .clearUnpinned: clearFrame
        ]

        expect(
            ClipboardHistoryTrayModel.hitTestControl(
                at: CGPoint(x: searchFrame.midX, y: searchFrame.midY),
                metrics: expanded,
                frames: frames
            ) == .searchField,
            "search field receives hits when tray is expanded"
        )
        expect(
            ClipboardHistoryTrayModel.hitTestControl(
                at: CGPoint(x: rowFrame.midX, y: rowFrame.midY),
                metrics: expanded,
                frames: frames
            ) == .historyRow,
            "history rows receive hits when tray is expanded"
        )
        expect(
            ClipboardHistoryTrayModel.hitTestControl(
                at: CGPoint(x: clearFrame.midX, y: clearFrame.midY),
                metrics: expanded,
                frames: frames
            ) == .clearUnpinned,
            "Clear Unpinned receives hits when tray is expanded"
        )
        expect(
            ClipboardHistoryTrayModel.hitTestControl(
                at: CGPoint(x: searchFrame.midX, y: searchFrame.midY),
                metrics: collapsed,
                frames: frames
            ) == nil,
            "search field is not clickable while the overlay tray is hidden"
        )

        let previewPoint = CGPoint(
            x: size.width - ClipboardHistoryTrayModel.trayWidth - 20,
            y: 40
        )
        expect(
            ClipboardHistoryTrayModel.region(at: previewPoint, metrics: expanded) == .preview,
            "preview panel region is recognized beside an expanded tray"
        )
    }

    static func testHistoryTrayAnchorModeAndPersistence() {
        expect(
            ClipboardHistoryTrayModel.isDockedLayout(isAnchored: true),
            "anchored mode uses docked layout"
        )
        expect(
            !ClipboardHistoryTrayModel.isDockedLayout(isAnchored: false),
            "hover mode is not docked"
        )
        expect(
            !ClipboardHistoryTrayModel.showsHoverPill(isAnchored: true),
            "hover pill hides while anchored"
        )
        expect(
            ClipboardHistoryTrayModel.showsHoverPill(isAnchored: false),
            "hover pill shows in hover mode"
        )

        let width: CGFloat = 1000
        expect(
            ClipboardHistoryTrayModel.mainEditorWidth(containerWidth: width, isAnchored: true)
                == width - ClipboardHistoryTrayModel.trayWidth,
            "anchored mode shrinks the main editor so the tray does not overlap toolbar"
        )
        expect(
            ClipboardHistoryTrayModel.mainEditorWidth(containerWidth: width, isAnchored: false)
                == width,
            "hover mode leaves the main editor full width (tray overlays)"
        )

        expect(
            ClipboardHistoryTrayModel.shouldKeepExpanded(
                pointerOverPill: false,
                pointerOverTray: false,
                pointerOverPreview: false,
                searchFieldFocused: false,
                isAnchored: true
            ),
            "anchored tray stays expanded regardless of pointer"
        )

        let suite = "systom.text.tests.historyTray.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        onMainActor {
            let store = SettingsStore(defaults: defaults)
            expect(!store.historyTrayAnchored, "history tray defaults to hover mode")
            store.historyTrayAnchored = true
            expect(defaults.bool(forKey: ClipboardHistoryTrayModel.anchoredDefaultsKey), "anchor preference writes UserDefaults")

            let reloaded = SettingsStore(defaults: defaults)
            expect(reloaded.historyTrayAnchored, "anchor preference persists across SettingsStore loads")

            reloaded.historyTrayAnchored = false
            expect(
                !defaults.bool(forKey: ClipboardHistoryTrayModel.anchoredDefaultsKey),
                "switching back to hover mode persists"
            )
        }
    }

    // MARK: - Stores

    static func testScratchpadStoreRoundTrip() {
        let url = makeTempFile(name: "scratchpads.json")
        defer {
            try? FileManager.default.removeItem(at: url.deletingLastPathComponent())
        }

        onMainActor {
            let store = ScratchpadStore(fileURL: url, saveDelay: 0)
            expect(!store.documents.isEmpty, "scratchpad seeds a starter note")
            let created = store.add(title: "API draft", body: "todo")
            expect(store.selectedID == created.id, "add selects new note")
            store.updateBody("todo\nmore", for: created.id)
            store.rename("  Draft  ", for: created.id)
            store.saveNow()
            expect(store.documents.first { $0.id == created.id }?.title == "Draft", "rename trims")
            expect(
                store.documents.first { $0.id == created.id }?.body == "todo\nmore",
                "body updated"
            )

            let reloaded = ScratchpadStore(fileURL: url, saveDelay: 0)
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

    static func testScratchpadReopenClosed() {
        let url = makeTempFile(name: "scratchpads.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        onMainActor {
            let store = ScratchpadStore(fileURL: url, saveDelay: 0)
            let doc = store.add(title: "Temp", body: "body")
            store.close(doc.id)
            expect(!store.documents.contains { $0.id == doc.id }, "closed removed")
            let reopened = store.reopenLastClosed()
            expect(reopened?.id == doc.id, "reopen last closed")
            expect(store.documents.contains { $0.id == doc.id }, "reopened present")
        }
    }

    static func testCheatsheetStoreRoundTrip() {
        let dir = makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        onMainActor {
            let store = CheatsheetStore(folderURL: dir)
            expect(!store.sheets.isEmpty, "cheatsheet seeds starters in empty folder")
            let sheet = store.add(title: "Shortcuts", body: "format")
            store.updateBody("format\ncopy", for: sheet.id)
            let mdURL = dir.appendingPathComponent(sheet.fileName)
            expect(FileManager.default.fileExists(atPath: mdURL.path), "writes .md file")

            let reloaded = CheatsheetStore(folderURL: dir)
            expect(
                reloaded.sheets.contains {
                    $0.title == "Shortcuts" && $0.body.contains("copy")
                },
                "cheatsheet persists across loads"
            )
        }
    }

    static func testCheatsheetStarters() {
        let dir = makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        onMainActor {
            let store = CheatsheetStore(folderURL: dir)
            expect(store.sheets.count >= 3, "three starter sheets")
            expect(store.sheets.contains { $0.title.contains("Git") }, "git starter")
            let snippets = MarkdownSnippetParser.codeSnippets(
                in: store.sheets.first { $0.title.contains("Git") }?.body ?? ""
            )
            expect(!snippets.isEmpty, "git starter has code blocks")
        }
    }

    // MARK: - Diff / Markdown / Stats

    static func testDiffEngine() {
        let identical = DiffEngine.compare(left: "a\nb", right: "a\nb")
        expect(identical.isIdentical, "identical diff")

        let changed = DiffEngine.compare(left: "a\nb\nc", right: "a\nx\nc")
        expect(changed.removedCount == 1, "one removal")
        expect(changed.addedCount == 1, "one addition")
        expect(changed.lines.contains { $0.kind == .removed && $0.text == "b" }, "removed b")
        expect(changed.lines.contains { $0.kind == .added && $0.text == "x" }, "added x")

        let unified = DiffEngine.unifiedString(left: "one", right: "two")
        expect(unified.contains("- one"), "unified removal")
        expect(unified.contains("+ two"), "unified addition")
    }

    static func testMarkdownParser() {
        let markdown = """
        # Title

        Intro paragraph.

        - item one
        - item two

        ```bash
        echo hello
        ```
        """
        let blocks = MarkdownSnippetParser.parse(markdown)
        expect(blocks.contains { if case .heading(_, 1, "Title") = $0 { return true }; return false }, "heading")
        expect(blocks.contains { if case .paragraph(_, "Intro paragraph.") = $0 { return true }; return false }, "paragraph")
        expect(blocks.contains { if case .listItem(_, "item one") = $0 { return true }; return false }, "list")
        let snippets = MarkdownSnippetParser.codeSnippets(in: markdown)
        expect(snippets == ["echo hello"], "code snippet extract")
    }

    static func testTextStats() {
        // "a\nb c" is 5 graphemes / UTF-8 bytes (a, newline, b, space, c).
        let stats = TextStats.measure("a\nb c")
        expect(stats.characters == 5, "chars")
        expect(stats.lines == 2, "lines")
        expect(stats.words == 3, "words")
        expect(stats.utf8Bytes == 5, "bytes")
    }

    static func testSidebarSectionTitles() {
        expect(SidebarSection.clipboard.title == "Clipboard", "clipboard title")
        expect(SidebarSection.scratchpad.title == "Scratchpad", "scratchpad title")
        expect(SidebarSection.cheatsheets.title == "Cheatsheets", "cheatsheets title")
        expect(SidebarSection.allCases.count == 3, "three sidebar sections")
    }

    static func testFuzzyTransformSearch() {
        let jsonHits = TextTransformEngine.fuzzyMatches(query: "json pretty")
        expect(jsonHits.contains(.jsonPretty2) || jsonHits.contains(.jsonPrettySorted), "fuzzy json")
        let jwtHits = TextTransformEngine.fuzzyMatches(query: "jwt")
        expect(jwtHits.contains(.jwtDecode), "fuzzy jwt")
        let formatHits = TextTransformEngine.fuzzyMatches(query: "format")
        expect(formatHits.contains(.autoFormat), "fuzzy format")
        let compactHits = TextTransformEngine.fuzzyMatches(query: "compact")
        expect(compactHits.contains(.autoCompact), "fuzzy compact")
        let all = TextTransformEngine.fuzzyMatches(query: "")
        expect(all.count == TextTransformID.allCases.count, "empty query returns all")
    }

    // MARK: - SystomSyntax / Formatters

    /// Exact dogfood snippet from the Systom.Text upgrade brief.
    static let nodeEvalDogfood =
        #"node -e 'let s="";process.stdin.setEncoding("utf8");process.stdin.on("data",d=>s+=d);"#
        + #"process.stdin.on("end",()=>{try{process.stdout.write("#
        + #"JSON.stringify(JSON.parse(s),null,2)+"\n")}catch(e){"#
        + #"console.error(String(e));process.exit(1)}})'"#

    static func testSystomSyntaxIntegration() {
        expect(SystomSyntaxVersion.current == "1.0.0", "SystomSyntax version pin")

        let js = SyntaxLanguage.detect(fileName: "app.js", content: "const x = 1;")
        expect(js == .javascript, "detect JS from filename")

        let shell = SyntaxLanguage.detect(fileName: nil, content: nodeEvalDogfood)
        expect(shell == .shell, "detect shell one-liner from content")

        let parsed = ShellOneLiner.parse(nodeEvalDogfood)
        expect(parsed != nil, "ShellOneLiner parses dogfood")
        expect(parsed?.interpreter == "node", "interpreter node")
        expect(parsed?.flag == "-e", "flag -e")
        expect(parsed?.embeddedLanguage == .javascript, "embedded JS")
        expect(parsed?.body.contains("process.stdin.setEncoding") == true, "body has stdin encoding")

        let highlighted = ContentHighlighting.highlight(
            #"const answer = 42; // done"#,
            language: .javascript,
            fontSize: 13
        )
        expect(highlighted.length > 0, "highlighter produces attributes")
        expect(highlighted.string.contains("answer"), "highlighter preserves text")
    }

    static func testShellOneLinerFormatAndCompactRoundTrip() {
        let formatted = ShellOneLinerTransform.format(nodeEvalDogfood, indentWidth: 2)
        expect(formatted != nil, "format returns result")
        guard let formatted else { return }

        expect(formatted.output.contains("\n"), "formatted output is multi-line")
        expect(formatted.output.hasPrefix("node -e"), "keeps node -e prefix")
        expect(formatted.output.contains("process.stdin.setEncoding"), "keeps body")
        expect(formatted.message.lowercased().contains("format"), "format message")

        // Still a parseable one-liner after formatting.
        let reparsed = ShellOneLiner.parse(formatted.output)
        expect(reparsed != nil, "formatted text still parses")
        expect(reparsed?.embeddedLanguage == .javascript, "still JS")
        expect(reparsed?.body.contains("JSON.stringify") == true, "body intact after format")

        // Via FormatCoordinator (no external tools required).
        do {
            let coordinated = try FormatCoordinator.format(
                nodeEvalDogfood,
                context: .init(indentWidth: 2, allowExternal: false)
            )
            expect(coordinated.output.contains("\n"), "coordinator formats multi-line")
            expect(coordinated.output.contains("node -e"), "coordinator keeps wrapper")
        } catch {
            expect(false, "coordinator format should succeed: \(error)")
        }

        let compacted = ShellOneLinerTransform.compact(formatted.output)
        expect(compacted != nil, "compact returns result")
        guard let compacted else { return }

        expect(!compacted.output.contains("\n"), "compacted is single-line")
        expect(compacted.output.hasPrefix("node -e '") || compacted.output.hasPrefix("node -e \""), "compact keeps wrapper")

        let roundTrip = ShellOneLiner.parse(compacted.output)
        expect(roundTrip != nil, "compacted still parses")
        expect(roundTrip?.body.contains("process.stdin.setEncoding") == true, "compact keeps semantics")
        expect(roundTrip?.body.contains("JSON.parse") == true, "compact keeps JSON.parse")

        // Quote safety: single quotes inside body must remain valid shell.
        let withQuote = #"node -e 'console.log('\''hi'\'')'"#
        if let parsedQuote = ShellOneLiner.parse(withQuote) {
            let again = ShellOneLinerTransform.wrap(
                oneLiner: parsedQuote,
                body: parsedQuote.body,
                multiline: false
            )
            expect(ShellOneLiner.parse(again) != nil, "re-wrap with quotes still parses")
        }

        do {
            let viaTransform = try TextTransformEngine.apply(.autoCompact, to: formatted.output)
            expect(!viaTransform.output.contains("\n"), "autoCompact single-line")
        } catch {
            expect(false, "autoCompact should succeed: \(error)")
        }
    }

    static func testUnrecognizedFormatDiagnostic() {
        do {
            _ = try FormatCoordinator.format(
                "xyzzy not a recognizable format at all",
                context: .init(allowExternal: false)
            )
            expect(false, "unrecognized format should throw")
        } catch let error as TextTransformError {
            let message = error.errorDescription ?? ""
            expect(message.contains("Couldn't detect a format"), "structured diagnostic message")
            expect(message.contains("Settings"), "points user at Settings")
        } catch {
            expect(false, "expected TextTransformError, got \(error)")
        }

        // Palette / transform path surfaces the same diagnostic (not silent).
        do {
            _ = try TextTransformEngine.apply(.autoFormat, to: "???")
            expect(false, "autoFormat should throw for nonsense")
        } catch {
            expect(
                error.localizedDescription.contains("Couldn't detect")
                    || error.localizedDescription.contains("format"),
                "autoFormat error is visible: \(error.localizedDescription)"
            )
        }
    }

    static func testExternalFormatterPersistenceAndExecution() {
        let dir = makeTempDir()
        let fileURL = dir.appendingPathComponent("formatters.json")

        onMainActor {
            let store = FormatterStore(fileURL: fileURL)
            expect(store.formatters.contains(where: { $0.isBuiltin }), "builtins present")

            var custom = CLIFormatter(
                name: "Identity Cat",
                kind: .command,
                command: "cat",
                languages: [.plainText, .javascript],
                matchPatterns: [#"(?i)\.txt$"#],
                enabled: true
            )
            store.add(custom)
            expect(store.formatters.contains(where: { $0.name == "Identity Cat" }), "custom added")

            if store.formatters.count >= 2, let lastID = store.formatters.last?.id {
                let previousID = store.formatters[store.formatters.count - 2].id
                store.move(id: lastID, direction: -1)
                expect(
                    store.formatters[store.formatters.count - 2].id == lastID,
                    "move up swaps with previous"
                )
                expect(store.formatters.last?.id == previousID, "previous item moved down")
                store.move(id: lastID, direction: 1)
                expect(store.formatters.last?.id == lastID, "move down restores order")
            } else {
                expect(false, "expected at least two formatters to reorder")
            }

            guard let saved = store.formatter(id: custom.id) ?? store.formatters.first(where: { $0.name == "Identity Cat" }) else {
                expect(false, "custom formatter missing after add")
                return
            }
            custom = saved
            custom.enabled = true
            store.update(custom)

            // Reload from disk.
            let reloaded = FormatterStore(fileURL: fileURL)
            expect(
                reloaded.formatters.contains(where: { $0.name == "Identity Cat" && $0.command == "cat" }),
                "formatter persists across reload"
            )
            expect(
                reloaded.matchingFormatters(for: .javascript).contains(where: { $0.command == "cat" }),
                "matches javascript language"
            )
        }

        // Command execution (stdin → stdout) without relying on prettier/etc.
        let catFormatter = CLIFormatter(
            name: "Cat",
            kind: .command,
            command: "cat",
            languages: [.plainText]
        )
        do {
            let output = try CLIFormatterRunner.format("hello-format\n", using: catFormatter)
            expect(output == "hello-format\n", "cat formatter echoes stdin")
        } catch {
            expect(false, "cat formatter should run: \(error)")
        }

        // Coordinator uses configured CLI when built-ins do not apply.
        let context = FormatCoordinator.Context(
            formatters: [
                CLIFormatter(
                    name: "Upper via tr",
                    kind: .command,
                    command: "tr '[:lower:]' '[:upper:]'",
                    languages: [.plainText],
                    enabled: true
                )
            ],
            indentWidth: 2,
            allowExternal: true
        )
        // plainText with no braces — built-in code formatter returns nil; CLI should run.
        // Use a language hint of plainText and text that ContentDetector won't claim.
        do {
            let result = try FormatCoordinator.format(
                "hello world",
                languageHint: .plainText,
                context: context
            )
            expect(result.output.trimmingCharacters(in: .whitespacesAndNewlines) == "HELLO WORLD", "CLI formatter applied")
        } catch {
            // tr may not be available in all sandboxes; still validate config wiring above.
            fputs("note: CLI tr formatter skipped: \(error)\n", stderr)
        }
    }

    static func testBuiltinJSFormatterHandlesArrowsAndStrings() {
        let source = #"let s="";process.stdin.on("data",d=>s+=d);const re=/a\/b/g;"#
        let formatted = BuiltinCodeFormatter.format(source, language: .javascript, indentWidth: 2)
        expect(formatted != nil, "JS builtin formats")
        guard let formatted else { return }
        expect(formatted.contains("=>"), "preserves arrow")
        expect(formatted.contains("/a"), "preserves regex start")
        expect(formatted.contains("\n"), "adds newlines")

        let compacted = BuiltinCodeFormatter.compact(formatted, language: .javascript)
        expect(compacted != nil, "JS builtin compacts")
        expect(compacted?.contains("\n") != true, "compact has no newlines")
    }

    static func testScratchpadLanguageOverridePersistence() {
        let file = makeTempFile(name: "scratchpads.json")
        onMainActor {
            let store = ScratchpadStore(fileURL: file, saveDelay: 0)
            let doc = store.add(title: "JS", body: "const x = 1;")
            store.updateLanguageOverride(SyntaxLanguage.javascript.rawValue, for: doc.id)
            store.saveNow()

            let reloaded = ScratchpadStore(fileURL: file, saveDelay: 0)
            let match = reloaded.documents.first(where: { $0.id == doc.id })
            expect(match?.languageOverride == SyntaxLanguage.javascript.rawValue, "language override persists")
        }
    }
}
