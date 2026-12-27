import Foundation

/// UpdateChecker coverage (split out to keep `SystomTextLogicTests` under
/// SwiftLint `type_body_length` with `--strict`).
enum UpdateCheckerLogicTests {
    static func runAll() {
        testVersionCompare()
        testReleaseJSONParsing()
    }

    static func testVersionCompare() {
        SystomTextLogicTests.expect(
            UpdateChecker.compareVersions("1.2.0", "1.2.0") == .orderedSame,
            "equal versions"
        )
        SystomTextLogicTests.expect(
            UpdateChecker.compareVersions("1.10.0", "1.2.0") == .orderedDescending,
            "1.10 > 1.2"
        )
        SystomTextLogicTests.expect(
            UpdateChecker.compareVersions("1.2.0", "1.2.1") == .orderedAscending,
            "1.2.0 < 1.2.1"
        )
        SystomTextLogicTests.expect(
            UpdateChecker.compareVersions("2", "1.9.9") == .orderedDescending,
            "major beats minor"
        )
        SystomTextLogicTests.expect(
            UpdateChecker.compareVersions("1.0", "1.0.0") == .orderedSame,
            "trailing zeros equal"
        )
        SystomTextLogicTests.expect(
            UpdateChecker.compareVersions("1.2.0-beta", "1.2.0") == .orderedSame,
            "non-numeric segment as 0"
        )
    }

    static func testReleaseJSONParsing() {
        let json = """
        {
          "tag_name": "v1.3.0",
          "html_url": "https://github.com/Shift2Labs/Systom.Text/releases/tag/v1.3.0",
          "body": "Fixes and polish.",
          "assets": [
            {
              "name": "Systom.Text-1.3.0.dmg",
              "browser_download_url": "https://github.com/Shift2Labs/Systom.Text/releases/download/v1.3.0/Systom.Text-1.3.0.dmg"
            },
            {
              "name": "checksums.txt",
              "browser_download_url": "https://example.com/checksums.txt"
            }
          ]
        }
        """
        do {
            let release = try UpdateChecker.parseRelease(from: Data(json.utf8))
            SystomTextLogicTests.expect(release.tag == "v1.3.0", "parses tag_name")
            SystomTextLogicTests.expect(release.version == "1.3.0", "strips v prefix")
            SystomTextLogicTests.expect(
                release.htmlURL.absoluteString
                    == "https://github.com/Shift2Labs/Systom.Text/releases/tag/v1.3.0",
                "parses html_url"
            )
            SystomTextLogicTests.expect(
                release.dmgURL?.absoluteString
                    == "https://github.com/Shift2Labs/Systom.Text/releases/download/v1.3.0/Systom.Text-1.3.0.dmg",
                "picks first .dmg asset"
            )
            SystomTextLogicTests.expect(
                release.notes == "Fixes and polish.",
                "parses release notes body"
            )
        } catch {
            SystomTextLogicTests.failures += 1
            fputs("FAIL: parseRelease unexpected \(error)\n", stderr)
        }

        let bareTag = #"{"tag_name":"2.0.0","html_url":"https://example.com/r"}"#
        do {
            let release = try UpdateChecker.parseRelease(from: Data(bareTag.utf8))
            SystomTextLogicTests.expect(release.tag == "2.0.0", "bare tag unchanged")
            SystomTextLogicTests.expect(release.version == "2.0.0", "bare tag version")
            SystomTextLogicTests.expect(release.dmgURL == nil, "no dmg when assets missing")
        } catch {
            SystomTextLogicTests.failures += 1
            fputs("FAIL: bare tag parse unexpected \(error)\n", stderr)
        }

        var threwEmpty = false
        do {
            _ = try UpdateChecker.parseRelease(from: Data(#"{"tag_name":"  "}"#.utf8))
        } catch {
            threwEmpty = true
        }
        SystomTextLogicTests.expect(threwEmpty, "empty tag_name throws")
    }
}
