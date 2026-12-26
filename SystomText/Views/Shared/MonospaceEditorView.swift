#if canImport(SystomSyntax)
import SystomSyntax
#endif
import AppKit
import SwiftUI

/// AppKit `NSTextView` wrapper tuned for code (no smart quotes / dash / correct) with live highlighting.
struct MonospaceEditorView: NSViewRepresentable {
    @Binding var text: String
    var isEditable: Bool = true
    var fontSize: CGFloat = 13
    var wordWrap: Bool = true
    var showLineNumbers: Bool = true
    var language: SyntaxLanguage = .plainText
    var onSelectionStats: ((TextStats) -> Void)?

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        guard let textView = scrollView.documentView as? NSTextView else {
            return scrollView
        }

        textView.delegate = context.coordinator
        textView.isRichText = true
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.usesFindBar = true
        textView.isEditable = isEditable
        textView.isSelectable = true
        textView.font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
        textView.textContainerInset = NSSize(width: 8, height: 10)
        textView.string = text
        applyWrap(wordWrap, to: textView, scrollView: scrollView)
        context.coordinator.applyHighlighting(to: textView)

        context.coordinator.textView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }
        let languageChanged = context.coordinator.parent.language != language
        let fontChanged = abs(context.coordinator.parent.fontSize - fontSize) > 0.01
        context.coordinator.parent = self

        if textView.string != text {
            let selected = textView.selectedRange()
            // Replace characters via textStorage so we can recolor without dropping the view.
            if let storage = textView.textStorage {
                storage.beginEditing()
                storage.replaceCharacters(
                    in: NSRange(location: 0, length: storage.length),
                    with: text
                )
                storage.endEditing()
            } else {
                textView.string = text
            }
            let maxLength = (text as NSString).length
            let location = min(selected.location, maxLength)
            let length = min(selected.length, maxLength - location)
            textView.setSelectedRange(NSRange(location: location, length: max(0, length)))
            context.coordinator.applyHighlighting(to: textView)
        } else if languageChanged || fontChanged {
            context.coordinator.applyHighlighting(to: textView)
        }

        textView.isEditable = isEditable
        applyWrap(wordWrap, to: textView, scrollView: scrollView)
    }

    private func applyWrap(_ wrap: Bool, to textView: NSTextView, scrollView: NSScrollView) {
        textView.textContainer?.widthTracksTextView = wrap
        if wrap {
            textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
            let width = max(scrollView.contentSize.width, 1)
            textView.textContainer?.containerSize = NSSize(
                width: width,
                height: CGFloat.greatestFiniteMagnitude
            )
            textView.isHorizontallyResizable = false
        } else {
            textView.textContainer?.containerSize = NSSize(
                width: CGFloat.greatestFiniteMagnitude,
                height: CGFloat.greatestFiniteMagnitude
            )
            textView.isHorizontallyResizable = true
        }
        scrollView.hasHorizontalScroller = !wrap
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: MonospaceEditorView
        weak var textView: NSTextView?
        private var isHighlighting = false

        init(parent: MonospaceEditorView) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            parent.text = textView.string
            applyHighlighting(to: textView)
            publishSelectionStats(textView)
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            publishSelectionStats(textView)
        }

        func applyHighlighting(to textView: NSTextView) {
            guard !isHighlighting, let storage = textView.textStorage else { return }
            isHighlighting = true
            defer { isHighlighting = false }
            let selected = textView.selectedRange()
            ContentHighlighting.apply(
                storage,
                language: parent.language,
                fontSize: parent.fontSize
            )
            let maxLength = storage.length
            let location = min(selected.location, maxLength)
            let length = min(selected.length, maxLength - location)
            textView.setSelectedRange(NSRange(location: location, length: max(0, length)))
        }

        private func publishSelectionStats(_ textView: NSTextView) {
            let range = textView.selectedRange()
            let selected: String
            if range.length > 0 {
                selected = (textView.string as NSString).substring(with: range)
            } else {
                selected = textView.string
            }
            parent.onSelectionStats?(TextStats.measure(selected))
        }
    }
}

/// Read-only attributed inspector (syntax-colored via SystomSyntax).
struct HighlightedTextView: NSViewRepresentable {
    let text: String
    var language: SyntaxLanguage = .plainText
    var fontSize: CGFloat = 13

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        guard let textView = scrollView.documentView as? NSTextView else { return scrollView }
        textView.isEditable = false
        textView.isSelectable = true
        textView.isRichText = true
        textView.textContainerInset = NSSize(width: 8, height: 10)
        textView.textStorage?.setAttributedString(
            ContentHighlighting.highlight(text, language: language, fontSize: fontSize)
        )
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }
        let attributed = ContentHighlighting.highlight(text, language: language, fontSize: fontSize)
        let current = textView.attributedString()
        if current.string != attributed.string
            || context.coordinator.lastLanguage != language
            || abs(context.coordinator.lastFontSize - fontSize) > 0.01 {
            textView.textStorage?.setAttributedString(attributed)
            context.coordinator.lastLanguage = language
            context.coordinator.lastFontSize = fontSize
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(language: language, fontSize: fontSize)
    }

    final class Coordinator {
        var lastLanguage: SyntaxLanguage
        var lastFontSize: CGFloat

        init(language: SyntaxLanguage, fontSize: CGFloat) {
            self.lastLanguage = language
            self.lastFontSize = fontSize
        }
    }
}
