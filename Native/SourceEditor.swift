import AppKit
import SwiftUI

enum VimMode {
    case normal, insert, visual, visualLine

    var label: String {
        switch self {
        case .normal: "NORMAL"
        case .insert: "INSERT"
        case .visual: "VISUAL"
        case .visualLine: "V-LINE"
        }
    }

    var isVisual: Bool { self == .visual || self == .visualLine }
}

struct SourceEditor: NSViewRepresentable {
    @Binding var text: String
    var vimEnabled: Bool
    @Binding var mode: VimMode
    @Environment(\.isEnabled) private var isEnabled

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = EditorScrollView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        scroll.autohidesScrollers = true
        scroll.borderType = .noBorder

        let editor = VimTextView.make(frame: scroll.contentView.bounds)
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
        editor.textColor = .labelColor
        editor.insertionPointColor = .labelColor
        editor.selectedTextAttributes[.backgroundColor] = NSColor.labelColor.withAlphaComponent(0.20)
        editor.font = .systemFont(ofSize: 14)
        editor.textContainerInset = NSSize(width: 12, height: 15)
        editor.textContainer?.lineFragmentPadding = 0
        editor.textContainer?.widthTracksTextView = true
        editor.defaultParagraphStyle = paragraphStyle
        editor.typingAttributes = [.font: NSFont.systemFont(ofSize: 14),
                                   .foregroundColor: NSColor.labelColor,
                                   .paragraphStyle: paragraphStyle]
        editor.autoresizingMask = [.width]
        editor.isVerticallyResizable = true
        editor.isHorizontallyResizable = false
        editor.setAccessibilityLabel("Source Notes")
        editor.setAccessibilityHelp("Add three to eight facts, one per line")
        scroll.documentView = editor
        let gutter = SourceFactGutter(scrollView: scroll, orientation: .verticalRuler)
        gutter.ruleThickness = 35
        gutter.clientView = editor
        scroll.hasVerticalRuler = true
        scroll.verticalRulerView = gutter
        scroll.rulersVisible = true
        return scroll
    }

    private var paragraphStyle: NSParagraphStyle {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 4
        return style
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let editor = scroll.documentView as? VimTextView else { return }
        context.coordinator.parent = self
        if editor.isEditable != isEnabled {
            if !isEnabled, editor.window?.firstResponder === editor {
                editor.window?.makeFirstResponder(nil)
            }
            editor.isEditable = isEnabled
        }
        editor.vimEnabled = vimEnabled
        if editor.string != text {
            editor.string = text
            editor.moveToBeginning()
            editor.scrollRangeToVisible(NSRange(location: 0, length: 0))
            editor.breakUndoCoalescing()
            scroll.verticalRulerView?.needsDisplay = true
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
            editor.enclosingScrollView?.verticalRulerView?.needsDisplay = true
        }
    }
}

private final class EditorScrollView: NSScrollView {
    override func reflectScrolledClipView(_ clipView: NSClipView) {
        super.reflectScrolledClipView(clipView)
        verticalRulerView?.needsDisplay = true
    }

    override func layout() {
        super.layout()
        guard let editor = documentView as? NSTextView else { return }
        let height = contentSize.height
        if editor.minSize.height != height {
            editor.minSize.height = height
        }
        if editor.frame.height < height {
            editor.setFrameSize(NSSize(width: contentSize.width, height: height))
        }
    }
}

final class VimTextView: NSTextView {
    // An explicit TextKit 1 stack lets the editor draw and place its modal cursor.
    private var backingStorage: NSTextStorage?

    static func make(frame: NSRect) -> VimTextView {
        let storage = NSTextStorage()
        let manager = NSLayoutManager()
        let container = NSTextContainer(size: NSSize(width: frame.width, height: .greatestFiniteMagnitude))
        manager.addTextContainer(container)
        storage.addLayoutManager(manager)
        let editor = VimTextView(frame: frame, textContainer: container)
        editor.backingStorage = storage
        return editor
    }

    var vimEnabled = false {
        didSet {
            guard oldValue != vimEnabled else { return }
            if mode.isVisual { leaveVisual() }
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
    private var yank = ""
    private var yankIsLine = false
    private var visualAnchor: Int?
    private var visualHead: Int?

    func moveToBeginning() {
        if mode.isVisual { leaveVisual() }
        go(to: 0)
    }

    override func keyDown(with event: NSEvent) {
        guard vimEnabled else { super.keyDown(with: event); return }
        let modifiers = event.modifierFlags.intersection([.command, .control, .option])
        guard !modifiers.contains(.command) else { super.keyDown(with: event); return }

        if event.keyCode == 53 {
            if mode.isVisual { leaveVisual() }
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
            if mode.isVisual { leaveVisual() }
            super.keyDown(with: event)
            return
        }
        let motions = [123: "h", 124: "l", 125: "j", 126: "k"]
        let command = motions[Int(event.keyCode)] ?? key
        let buffer = string as NSString
        let cursor = min(visualHead ?? selectedRange().location, buffer.length)
        let bounds = lineBounds(in: buffer, at: cursor)
        if mode.isVisual {
            handleVisual(command, buffer: buffer, cursor: cursor, bounds: bounds)
            return
        }

        if let pendingKey {
            self.pendingKey = nil
            switch (pendingKey, command) {
            case ("g", "g"): go(to: 0); return
            case ("d", "d"): yankLine(bounds, delete: true); return
            case ("y", "y"): yankLine(bounds, delete: false); return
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
        case "g", "d", "y": pendingKey = command
        case "v", "V":
            visualAnchor = cursor
            visualHead = cursor
            mode = command == "v" ? .visual : .visualLine
            selectVisual(in: buffer)
        case "x":
            if cursor < bounds.contentEnd {
                let range = buffer.rangeOfComposedCharacterSequence(at: cursor)
                yank = buffer.substring(with: range)
                yankIsLine = false
                insertText("", replacementRange: range)
            }
        case "p":
            if yankIsLine {
                let prefix = bounds.contentEnd == bounds.end && bounds.end > 0 ? "\n" : ""
                insertText(prefix + yank, replacementRange: NSRange(location: bounds.end, length: 0))
            } else if !yank.isEmpty {
                if cursor < bounds.contentEnd { moveRight(nil) }
                insertText(yank, replacementRange: selectedRange())
            }
        case "P":
            let location = yankIsLine ? bounds.start : cursor
            if !yank.isEmpty { insertText(yank, replacementRange: NSRange(location: location, length: 0)) }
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

    private func handleVisual(_ key: String, buffer: NSString, cursor: Int, bounds: LineBounds) {
        if key == "v" || key == "V" {
            let newMode: VimMode = key == "v" ? .visual : .visualLine
            if mode == newMode { leaveVisual() }
            else { mode = newMode; selectVisual(in: buffer) }
            return
        }
        if ["y", "d", "x", "c"].contains(key) {
            let range = selectedRange()
            yank = buffer.substring(with: range)
            yankIsLine = mode == .visualLine
            if yankIsLine && yank.last?.isNewline != true { yank += "\n" }
            leaveVisual()
            if key == "y" {
                go(to: range.location)
            } else {
                breakUndoCoalescing()
                insertText("", replacementRange: range)
                if key == "c" { startInsert() }
            }
            return
        }

        let oldPending = pendingKey
        pendingKey = nil
        if key == "g" {
            if oldPending == "g" {
                visualHead = 0
                selectVisual(in: buffer)
            } else {
                pendingKey = "g"
            }
            return
        }

        let selection = selectedRange()
        go(to: cursor)
        if move(key, in: buffer, from: cursor, bounds: bounds) {
            visualHead = selectedRange().location
            selectVisual(in: buffer)
        } else {
            setSelectedRange(selection)
        }
    }

    private func selectVisual(in buffer: NSString) {
        guard let anchor = visualAnchor, let head = visualHead else { return }
        let first = min(anchor, head)
        let last = max(anchor, head)
        let start = mode == .visualLine ? lineBounds(in: buffer, at: first).start : first
        let end: Int
        if mode == .visualLine {
            end = lineBounds(in: buffer, at: last).end
        } else if last < buffer.length {
            end = NSMaxRange(buffer.rangeOfComposedCharacterSequence(at: last))
        } else {
            end = buffer.length
        }
        setSelectedRange(NSRange(location: start, length: end - start))
        scrollRangeToVisible(NSRange(location: head, length: 0))
    }

    private func leaveVisual() {
        let head = visualHead ?? selectedRange().location
        visualAnchor = nil
        visualHead = nil
        mode = .normal
        go(to: min(head, (string as NSString).length))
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

    private func yankLine(_ bounds: LineBounds, delete: Bool) {
        let buffer = string as NSString
        let range = NSRange(location: bounds.start, length: bounds.end - bounds.start)
        let line = buffer.substring(with: range)
        yank = line.last?.isNewline == true ? line : line + "\n"
        yankIsLine = true
        if delete, range.length > 0 {
            breakUndoCoalescing()
            insertText("", replacementRange: range)
        }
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

    override func setSelectedRange(_ charRange: NSRange) {
        super.setSelectedRange(charRange)
        if vimEnabled { needsDisplay = true }
    }

    override func becomeFirstResponder() -> Bool {
        let accepted = super.becomeFirstResponder()
        if accepted { needsDisplay = true }
        return accepted
    }

    override func resignFirstResponder() -> Bool {
        let accepted = super.resignFirstResponder()
        if accepted {
            if mode.isVisual { leaveVisual() }
            needsDisplay = true
        }
        return accepted
    }

    override func mouseDown(with event: NSEvent) {
        if mode.isVisual { leaveVisual() }
        super.mouseDown(with: event)
        if vimEnabled { needsDisplay = true }
    }

    override func drawInsertionPoint(in rect: NSRect, color: NSColor, turnedOn: Bool) {
        if !vimEnabled || mode == .insert {
            super.drawInsertionPoint(in: rect, color: color, turnedOn: turnedOn)
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard vimEnabled, mode != .insert, window?.firstResponder === self,
              let container = textContainer, let manager = layoutManager else { return }
        let buffer = string as NSString
        let position = min(visualHead ?? selectedRange().location, buffer.length)
        let rect: NSRect
        if position < buffer.length {
            let glyph = manager.glyphIndexForCharacter(at: position)
            rect = manager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: container)
        } else if manager.extraLineFragmentTextContainer == container {
            rect = manager.extraLineFragmentUsedRect
        } else if buffer.length > 0 {
            let glyph = manager.glyphIndexForCharacter(at: buffer.length - 1)
            let last = manager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: container)
            rect = NSRect(x: last.maxX, y: last.minY, width: 7, height: last.height)
        } else {
            rect = NSRect(x: 0, y: 0, width: 7, height: 17)
        }
        let origin = textContainerOrigin
        let block = NSRect(x: origin.x + rect.minX, y: origin.y + rect.minY + 1,
                           width: min(15, max(7, rect.width)), height: max(14, rect.height - 2))
        NSColor.labelColor.withAlphaComponent(mode.isVisual ? 0.55 : 0.41).setFill()
        NSBezierPath(roundedRect: block, xRadius: 1, yRadius: 1).fill()
    }
}

private final class SourceFactGutter: NSRulerView {
    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        guard let editor = clientView as? NSTextView, let manager = editor.layoutManager,
              let container = editor.textContainer else { return }
        manager.ensureLayout(for: container)
        let notes = editor.string
        let origin = editor.textContainerOrigin
        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        var id = 0

        notes.enumerateSubstrings(in: notes.startIndex..<notes.endIndex, options: .byLines) { line, range, _, _ in
            guard let line, !line.trimmingCharacters(in: .whitespaces).isEmpty else { return }
            id += 1
            let characters = NSRange(range, in: notes)
            let firstGlyph = manager.glyphIndexForCharacter(at: characters.location)
            let lastGlyph = manager.glyphIndexForCharacter(at: NSMaxRange(characters) - 1)
            var firstLineRange = NSRange()
            let firstLine = manager.lineFragmentUsedRect(forGlyphAt: firstGlyph, effectiveRange: &firstLineRange)
            let secondGlyph = NSMaxRange(firstLineRange)
            let centerY: CGFloat
            if secondGlyph <= lastGlyph {
                let secondLine = manager.lineFragmentUsedRect(forGlyphAt: secondGlyph, effectiveRange: nil)
                centerY = (firstLine.midY + secondLine.midY) / 2
            } else {
                centerY = firstLine.midY
            }
            let point = self.convert(NSPoint(x: 0, y: origin.y + centerY), from: editor)
            let marker = NSRect(x: 12, y: point.y - 11.5, width: 23, height: 23)
            guard dirtyRect.intersects(marker) else { return }
            let ink = FactIdentity.ink(for: id, dark: isDark)
            FactIdentity.fill(for: id, dark: isDark).setFill()
            NSBezierPath(ovalIn: marker).fill()

            let label = NSAttributedString(string: FactIdentity.label(for: id), attributes: [
                .font: NSFont.monospacedSystemFont(ofSize: 9, weight: .semibold),
                .foregroundColor: ink
            ])
            let size = label.size()
            label.draw(at: NSPoint(x: marker.midX - size.width / 2, y: marker.midY - size.height / 2))

        }
    }
}
