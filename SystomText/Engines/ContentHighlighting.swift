#if canImport(SystomSyntax)
import SystomSyntax
#endif
import AppKit
import Foundation

/// Thin adapter around SystomSyntax for Scratchpad / Clipboard highlighting.
enum ContentHighlighting {
    static func resolveLanguage(
        text: String,
        fileName: String? = nil,
        override: SyntaxLanguage? = nil
    ) -> SyntaxLanguage {
        if let override {
            return override
        }
        return SyntaxLanguage.detect(fileName: fileName, content: text)
    }

    static func language(from kind: ContentKind) -> SyntaxLanguage {
        switch kind {
        case .json: return .json
        case .xml: return .xml
        case .yaml: return .yaml
        case .sql: return .sql
        case .markdown: return .markdown
        case .jwt, .url, .base64, .plainText: return .plainText
        }
    }

    static func highlight(
        _ text: String,
        language: SyntaxLanguage,
        fontSize: CGFloat = 13
    ) -> NSAttributedString {
        let font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        return SyntaxHighlighter.highlight(text, language: language, font: font)
    }

    static func apply(
        _ textStorage: NSTextStorage,
        language: SyntaxLanguage,
        fontSize: CGFloat = 13
    ) {
        let font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        SyntaxHighlighter.apply(textStorage, language: language, font: font)
    }
}
