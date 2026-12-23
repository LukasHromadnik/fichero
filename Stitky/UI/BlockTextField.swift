import SwiftUI
import UIKit

/// Single-line text field for one text block. UIKit-backed because SwiftUI's `TextField`
/// can't report Backspace in an empty field or keep the keyboard open on Return.
struct BlockTextField: UIViewRepresentable {
    let text: String
    let placeholder: String
    let font: UIFont
    let isFocused: Bool
    let onChange: (String) -> Void
    let onReturn: () -> Void
    let onDeleteWhenEmpty: () -> Void
    let onFocus: () -> Void
    let onBlur: () -> Void
    /// "Done" in the keyboard toolbar.
    let onDone: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    func makeUIView(context: Context) -> Field {
        let field = Field()
        field.delegate = context.coordinator
        field.returnKeyType = .next
        field.adjustsFontForContentSizeCategory = true
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.addTarget(context.coordinator, action: #selector(Coordinator.editingChanged(_:)), for: .editingChanged)
        field.onDeleteWhenEmpty = { [weak coordinator = context.coordinator] in coordinator?.parent.onDeleteWhenEmpty() }
        // SwiftUI's `.toolbar(placement: .keyboard)` doesn't reach UIKit fields; use an accessory view.
        let toolbar = UIToolbar()
        toolbar.items = [
            UIBarButtonItem(systemItem: .flexibleSpace),
            UIBarButtonItem(title: String(localized: "Done"), style: .plain, target: context.coordinator,
                            action: #selector(Coordinator.done)),
        ]
        toolbar.sizeToFit()
        // Transparent gap below the toolbar so "Done" doesn't sit on the keyboard's top edge.
        let gap: CGFloat = 8
        let accessory = UIView(frame: CGRect(x: 0, y: 0, width: toolbar.bounds.width,
                                             height: toolbar.bounds.height + gap))
        accessory.autoresizingMask = .flexibleWidth
        toolbar.frame.origin = .zero
        toolbar.autoresizingMask = .flexibleWidth
        accessory.addSubview(toolbar)
        field.inputAccessoryView = accessory
        return field
    }

    func updateUIView(_ field: Field, context: Context) {
        context.coordinator.parent = self
        if field.text != text { field.text = text }
        if field.placeholder != placeholder { field.placeholder = placeholder }
        if field.font != font { field.font = font }
        field.isEnabled = context.environment.isEnabled
        field.wantsFocus = isFocused
        if isFocused {
            field.focusAtEnd()
        } else if field.isFirstResponder {
            // Deferred, so a sibling taking focus in the same update keeps the keyboard up.
            DispatchQueue.main.async {
                if !field.wantsFocus && field.isFirstResponder { field.resignFirstResponder() }
            }
        }
    }

    final class Field: UITextField {
        var onDeleteWhenEmpty: (() -> Void)?
        var wantsFocus = false

        override func deleteBackward() {
            if text?.isEmpty ?? true { onDeleteWhenEmpty?() } else { super.deleteBackward() }
        }

        /// Fields created in the same update (new block) aren't in a window yet.
        override func didMoveToWindow() {
            super.didMoveToWindow()
            if wantsFocus { focusAtEnd() }
        }

        func focusAtEnd() {
            guard window != nil, !isFirstResponder, becomeFirstResponder() else { return }
            selectedTextRange = textRange(from: endOfDocument, to: endOfDocument)
        }
    }

    final class Coordinator: NSObject, UITextFieldDelegate {
        var parent: BlockTextField

        init(parent: BlockTextField) { self.parent = parent }

        @objc func done() {
            parent.onDone()
        }

        @objc func editingChanged(_ field: UITextField) {
            parent.onChange(field.text ?? "")
        }

        /// Pasted text with line breaks goes to the doc whole; it splits it into blocks.
        func textField(_ field: UITextField, shouldChangeCharactersIn range: NSRange,
                       replacementString string: String) -> Bool {
            guard string.rangeOfCharacter(from: .newlines) != nil else { return true }
            let current = (field.text ?? "") as NSString
            parent.onChange(current.replacingCharacters(in: range, with: string))
            return false
        }

        func textFieldShouldReturn(_ field: UITextField) -> Bool {
            parent.onReturn()
            return false
        }

        // Focus changes can fire inside a SwiftUI update; report them afterwards, in order.
        func textFieldDidBeginEditing(_ field: UITextField) {
            // A user tap focuses before SwiftUI knows; cancel any resign queued by a stale update.
            (field as? Field)?.wantsFocus = true
            DispatchQueue.main.async { self.parent.onFocus() }
        }

        func textFieldDidEndEditing(_ field: UITextField) {
            DispatchQueue.main.async { self.parent.onBlur() }
        }
    }
}
