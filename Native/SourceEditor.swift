import AppKit
import SwiftUI

enum VimMode {
    case normal, insert

    var label: String {
        switch self {
        case .normal: "NORMAL"
        case .insert: "INSERT"
        }
    }
}

struct SourceEditor: NSViewRepresentable {
    @Binding var text: String
    var vimEnabled: Bool
    @Binding var mode: VimMode

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder

        let editor = VimTextView(frame: scroll.contentView.bounds)
        editor.delegate = context.coordinator
        editor.onModeChange = { [weak coordinator = context.coordinator] mode in
            guard let coordinator, coordinator.parent.mode != mode else { return }
            coordinator.parent.mode = mode
        }
        editor.backgroundColor = .clear
        editor.drawsBackground = false
        editor.isRichText = false
        editor.importsGraphics = false
        editor.allowsUndo = true
        editor.isAutomaticQuoteSubstitutionEnabled = false
        editor.isAutomaticDashSubstitutionEnabled = false
        editor.isAutomaticTextReplacementEnabled = false
        editor.isAutomaticSpellingCorrectionEnabled = false
        editor.textContainer?.widthTracksTextView = true
        editor.autoresizingMask = [.width]
        editor.isVerticallyResizable = true
        editor.isHorizontallyResizable = false
        editor.setAccessibilityLabel("Source Notes")
        editor.setAccessibilityHelp("Add three to eight facts, one per line")
        scroll.documentView = editor
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let editor = scroll.documentView as? VimTextView else { return }
        context.coordinator.parent = self
        editor.vimEnabled = vimEnabled
        if editor.string != text {
            editor.string = text
            editor.moveToBeginning()
            editor.scrollRangeToVisible(NSRange(location: 0, length: 0))
            editor.breakUndoCoalescing()
        }
    }

    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: SourceEditor

        init(_ parent: SourceEditor) {
            self.parent = parent
        }

        func textDidChange(_ notification: Notification) {
            guard let editor = notification.object as? NSTextView else { return }
            parent.text = editor.string
        }
    }
}

final class VimTextView: NSTextView {
    var vimEnabled = false {
        didSet {
            guard oldValue != vimEnabled else { return }
            mode = vimEnabled ? .normal : .insert
            pendingKey = nil
            needsDisplay = true
        }
    }

    var onModeChange: ((VimMode) -> Void)?
    private var mode: VimMode = .insert {
        didSet {
            guard oldValue != mode else { return }
            onModeChange?(mode)
            needsDisplay = true
        }
    }

    private var pendingKey: String?

    func moveToBeginning() {
        go(to: 0)
    }

    override func keyDown(with event: NSEvent) {
        guard vimEnabled else { super.keyDown(with: event); return }
        let modifiers = event.modifierFlags.intersection([.command, .control, .option])
        guard !modifiers.contains(.command) else { super.keyDown(with: event); return }

        if event.keyCode == 53 {
            if mode == .insert {
                breakUndoCoalescing()
                mode = .normal
            }
            pendingKey = nil
            return
        }

        guard mode != .insert else { super.keyDown(with: event); return }
        guard let key = event.charactersIgnoringModifiers else { return }
        if modifiers.contains(.control) {
            if key.lowercased() == "r" { undoManager?.redo() }
            return
        }
        guard modifiers.isEmpty else { return }

        if event.keyCode == 48 {
            super.keyDown(with: event)
            return
        }
        let motions = [123: "h", 124: "l", 125: "j", 126: "k"]
        let command = motions[Int(event.keyCode)] ?? key
        let buffer = string as NSString
        let cursor = min(selectedRange().location, buffer.length)
        let bounds = lineBounds(in: buffer, at: cursor)
        if let pendingKey {
            self.pendingKey = nil
            switch (pendingKey, command) {
            case ("g", "g"): go(to: 0); return
            default: break
            }
        }
        if move(command, in: buffer, from: cursor, bounds: bounds) { return }

        switch command {
        case "i": startInsert()
        case "a":
            if cursor < bounds.contentEnd { moveRight(nil) }
            startInsert()
        case "I": go(to: bounds.start); startInsert()
        case "A": go(to: bounds.contentEnd); startInsert()
        case "o":
            insertText("\n", replacementRange: NSRange(location: bounds.contentEnd, length: 0))
            startInsert()
        case "O":
            insertText("\n", replacementRange: NSRange(location: bounds.start, length: 0))
            go(to: bounds.start)
            startInsert()
        case "g": pendingKey = command
        case "u": undoManager?.undo()
        default: break
        }
    }

    private typealias LineBounds = (start: Int, end: Int, contentEnd: Int)

    private func lineBounds(in buffer: NSString, at location: Int) -> LineBounds {
        var start = 0
        var end = 0
        var contentEnd = 0
        buffer.getLineStart(&start, end: &end, contentsEnd: &contentEnd,
                            for: NSRange(location: location, length: 0))
        return (start, end, contentEnd)
    }

    private func move(_ key: String, in buffer: NSString, from cursor: Int, bounds: LineBounds) -> Bool {
        switch key {
        case "h": if cursor > bounds.start { moveLeft(nil) }
        case "l": if cursor < bounds.contentEnd { moveRight(nil) }
        case "j": moveDown(nil)
        case "k": moveUp(nil)
        case "w": go(to: nextWord(in: buffer, from: cursor))
        case "b": moveWordLeft(nil)
        case "e": moveWordRight(nil)
        case "0": go(to: bounds.start)
        case "$": go(to: bounds.contentEnd)
        case "G": go(to: lineBounds(in: buffer, at: buffer.length).start)
        default: return false
        }
        needsDisplay = true
        return true
    }

    private func startInsert() {
        breakUndoCoalescing()
        mode = .insert
    }

    private func go(to location: Int) {
        let range = NSRange(location: location, length: 0)
        setSelectedRange(range)
        scrollRangeToVisible(range)
    }

    private func nextWord(in buffer: NSString, from location: Int) -> Int {
        var index = location
        var passedWord = false
        while index < buffer.length {
            let range = buffer.rangeOfComposedCharacterSequence(at: index)
            let isWhitespace = buffer.substring(with: range).allSatisfy(\.isWhitespace)
            if passedWord && !isWhitespace { return index }
            passedWord = passedWord || isWhitespace
            index = NSMaxRange(range)
        }
        return index
    }
}
