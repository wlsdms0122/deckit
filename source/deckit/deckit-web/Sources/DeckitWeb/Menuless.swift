//
//  Menuless.swift
//  DeckitWeb
//
//  Created by JSilver on 12/4/26.
//

import Foundation

// WebKit opens a menu of its own on a press whose `contextmenu` the page did not prevent, and on a press of the main
// button or Space on a `select` that shows one option at a time; and a window of its own on a click of the main button
// or Space on an `input` of type `date`, `datetime-local` or `color` that is not read-only. Only the machine's screen
// would show them. The script, run at the start of every frame in each world, prevents those before any listener hears
// them, so none opens; the event tells each world only what that world's listeners did to it, and goes on to them as
// before. An element is told by its tag, not its class: one made in another document, as a window's content is, keeps
// that document's. `showPicker()` of such an `input`, which opens its window whatever is prevented, throws.
enum Menuless {
    // The handler deckit's world posts on, and the message of the alert shown in place of what a prevented press or
    // key would open.
    static let handler = "unsupported"
    static let unsupported = "This control is not supported yet."

    // The script, which posts on the handler `handler`, where one is given, each press or key held but `contextmenu`.
    static func script(posting handler: String?) -> String {
        """
        (() => {
            const prevent = Event.prototype.preventDefault;
            const take = (event) => {
                let prevented = false;
                Object.defineProperties(event, {
                    preventDefault: { value() { prevented ||= event.cancelable; } },
                    defaultPrevented: { get: () => prevented },
                    returnValue: { get: () => !prevented, set(value) { if (!value) event.preventDefault(); } }
                });
                prevent.call(event);
            };
            const windowed = ['date', 'datetime-local', 'color'];
            const opens = ({ type, target, button, key }) =>
                (type === 'keydown' ? key === ' ' :
                    button === 0 && type === (target.localName === 'select' ? 'mousedown' : 'click')) &&
                (target.localName === 'select' ? !target.multiple && target.size <= 1 :
                    target.localName === 'input' && !target.readOnly && windowed.includes(target.type));
            const { showPicker } = HTMLInputElement.prototype;
            HTMLInputElement.prototype.showPicker = function () {
                if (windowed.includes(this.type)) throw new DOMException('Not supported', 'NotSupportedError');
                return showPicker.call(this);
            };
            addEventListener('contextmenu', (event) => event.isTrusted && take(event), true);
            for (const type of ['mousedown', 'click', 'keydown']) {
                addEventListener(type, (event) => {
                    if (!event.isTrusted || !opens(event)) return;
                    take(event);
                    \(handler.map { name in "webkit.messageHandlers.\(name).postMessage('');" } ?? "")
                }, true);
            }
        })();
        """
    }
}
