import AppKit
import SwiftUI

/// AppKit `NSTextView` wrapper tuned for code/JSON (no smart quotes / dash / correct).
struct MonospaceEditorView: NSViewRepresentable {
    @Binding var text: String
    var isEditable: Bool = true
    var fontSize: CGFloat = 13
    var wordWrap: Bool = true
    var showLineNumbers: Bool = true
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
        textView.isRichText = false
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

        context.coordinator.textView = textView
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }
        context.coordinator.parent = self
        if textView.string != text {
            let selected = textView.selectedRange()
            textView.string = text
            let max = (text as NSString).length
            textView.setSelectedRange(NSRange(location: min(selected.location, max), length: 0))
        }
        textView.isEditable = isEditable
        textView.font = NSFont.monospacedSystemFont(ofSize: fontSize, weight: .regular)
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

        init(parent: MonospaceEditorView) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            parent.text = textView.string
            publishSelectionStats(textView)
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            publishSelectionStats(textView)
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

/// Read-only attributed inspector (syntax-colored).
struct HighlightedTextView: NSViewRepresentable {
    let text: String
    let kind: ContentKind
    var fontSize: CGFloat = 13

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        guard let textView = scrollView.documentView as? NSTextView else { return scrollView }
        textView.isEditable = false
        textView.isSelectable = true
        textView.isRichText = true
        textView.textContainerInset = NSSize(width: 8, height: 10)
        textView.textStorage?.setAttributedString(
            SyntaxHighlighter.highlight(text, kind: kind, fontSize: fontSize)
        )
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        guard let textView = scrollView.documentView as? NSTextView else { return }
        let attributed = SyntaxHighlighter.highlight(text, kind: kind, fontSize: fontSize)
        if textView.attributedString().string != attributed.string {
            textView.textStorage?.setAttributedString(attributed)
        }
    }
}
