//
//  WebTabScript.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import WebKit

// Deckit's script in a web page's main frame, in a world of its own the site does not reach: it tells the page's
// icon (`{ op: "icon", url }`) and whether it plays sound (`{ op: "audible", on }`) to the handler `deckit`, keeps its
// media silent while it is muted (`__deckit.mute(on)`), counts a text's matches (`__deckit.count(text, matchCase)`)
// and drops the selection (`__deckit.unselect()`). In the page's own world, in every frame, `site` is the page's
// Notification and clipboard, each call a word to the handler `deckit` there, answered in that frame. A document's
// `permission` starts `granted` where its origin is one of `allowed`; one that starts `default` waits for its site to
// be let have notifications (`{ op: "news" }`, true once it is), a notification shown (`{ op: "show", title, body, silent }`, its number
// or false), the click of one (`{ op: "click", notification }`, true once clicked), notifications asked for
// (`{ op: "request" }`), the clipboard's text read (`{ op: "read" }`, null where refused) and written
// (`{ op: "write", text }`, whether it was).
@MainActor
enum WebTabScript {
    // MARK: - Property
    static let world = WKContentWorld.world(name: "deckit")
    static let handler = "deckit"

    static func site(allowed: [String]) -> String {
        let origins = (try? JSONSerialization.data(withJSONObject: allowed)).flatMap { data in
            String(data: data, encoding: .utf8)
        }

        return """
        (() => {
            const handler = window.webkit?.messageHandlers?.deckit;
            if (!handler || window.__deckitSite) return;
            Object.defineProperty(window, '__deckitSite', { value: true });
            const ask = handler.postMessage.bind(handler);
            let permission = new Set(\(origins ?? "[]")).has(window.origin) ? 'granted' : 'default';
            const fire = (target, type) => {
                const event = new Event(type);
                target.dispatchEvent(event);
                const listener = target['on' + type];
                if (typeof listener !== 'function') return;
                try {
                    listener.call(target, event);
                } catch (error) {
                    setTimeout(() => { throw error; });
                }
            };
            const live = new Set();
            class Notification extends EventTarget {
                constructor(title, options) {
                    super();
                    if (arguments.length === 0)
                        throw new TypeError(
                            "Failed to construct 'Notification': 1 argument required, but only 0 present."
                        );
                    const o = options || {};
                    const text = (value) => (value === undefined ? '' : String(value));
                    Object.assign(this, {
                        title: String(title), body: text(o.body), tag: text(o.tag), icon: text(o.icon),
                        badge: text(o.badge), image: text(o.image), lang: text(o.lang), dir: o.dir || 'auto',
                        data: o.data === undefined ? null : o.data, silent: !!o.silent, renotify: !!o.renotify,
                        requireInteraction: !!o.requireInteraction, timestamp: o.timestamp || Date.now(),
                        actions: [], onclick: null, onshow: null, onerror: null, onclose: null,
                    });
                    setTimeout(async () => {
                        if (permission !== 'granted') return fire(this, 'error');
                        const { title, body, silent } = this;
                        const notification = await ask({ op: 'show', title, body, silent });
                        if (notification === false) return fire(this, 'error');
                        live.add(this);
                        fire(this, 'show');
                        if ((await ask({ op: 'click', notification })) === true && live.has(this)) fire(this, 'click');
                    });
                }
                close() {
                    if (live.delete(this)) fire(this, 'close');
                }
                static get permission() {
                    return permission;
                }
                static get maxActions() {
                    return 2;
                }
                static requestPermission(callback) {
                    const answer = permission !== 'default'
                        ? Promise.resolve(permission)
                        : ask({ op: 'request' }).then((ok) => (permission = ok ? 'granted' : 'denied'));
                    if (typeof callback === 'function') answer.then(callback);
                    return answer;
                }
            }
            Object.defineProperty(window, 'Notification', { value: Notification, writable: true, configurable: true });
            if (permission === 'default')
                ask({ op: 'news' }).then((granted) => {
                    if (permission === 'default' && granted === true) permission = 'granted';
                });
            const permissions = navigator.permissions;
            if (permissions && typeof permissions.query === 'function') {
                const query = permissions.query.bind(permissions);
                permissions.query = (about) => about && about.name === 'notifications'
                    ? Promise.resolve(Object.assign(new EventTarget(), {
                        name: 'notifications', onchange: null, state: permission === 'default' ? 'prompt' : permission,
                    }))
                    : query(about);
            }
            const clipboard = navigator.clipboard;
            if (!clipboard) return;
            const reach = async (op, text) => {
                const answer = await ask({ op, text });
                if (answer === null || answer === false)
                    throw new DOMException('The site may not reach the clipboard', 'NotAllowedError');
                return op === 'read' ? answer : undefined;
            };
            const own = {
                readText: () => reach('read'),
                writeText: (data) => reach('write', String(data)),
            };
            for (const [name, value] of Object.entries(own))
                Object.defineProperty(Object.getPrototypeOf(clipboard), name, {
                    value, writable: true, configurable: true,
                });
        })();
        """
    }

    static let source = """
        (() => {
            if (window.__deckit) return;
            const post = (message) => window.webkit.messageHandlers.deckit.postMessage(message);
            let mute = false;
            let audible = false;
            let icon = null;
            const silenced = new WeakSet();
            const media = () => document.querySelectorAll('audio, video');
            const quiet = (el) => {
                if (!mute || el.muted) return;
                el.muted = true;
                silenced.add(el);
            };
            const report = () => {
                const on = [...media()].some((el) => !el.paused && !el.muted && el.volume > 0 && el.readyState > 2);
                if (on === audible) return;
                audible = on;
                post({ op: 'audible', on });
            };
            for (const type of ['play', 'playing', 'pause', 'ended', 'volumechange', 'emptied'])
                document.addEventListener(type, (event) => {
                    if (!(event.target instanceof HTMLMediaElement)) return;
                    quiet(event.target);
                    report();
                }, true);
            const tellIcon = () => {
                const link = [...document.querySelectorAll('link[rel][href]')]
                    .find((each) => /(^|\\s)icon(\\s|$)/i.test(each.rel));
                const web = /^https?:$/.test(location.protocol);
                const url = link ? link.href : web ? location.origin + '/favicon.ico' : '';
                if (url === icon) return;
                icon = url;
                post({ op: 'icon', url });
            };
            const watchIcon = () => {
                tellIcon();
                new MutationObserver(tellIcon).observe(document.head || document.documentElement, {
                    childList: true, subtree: true, attributes: true, attributeFilter: ['href', 'rel'],
                });
            };
            if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', watchIcon);
            else watchIcon();
            window.__deckit = {
                mute: (on) => {
                    mute = on;
                    for (const el of media()) {
                        if (on) quiet(el);
                        else if (silenced.delete(el)) el.muted = false;
                    }
                    report();
                },
                count: (text, matchCase) => {
                    const body = document.body?.innerText || '';
                    const haystack = matchCase ? body : body.toLowerCase();
                    const needle = matchCase ? text : text.toLowerCase();
                    let found = 0;
                    if (!needle) return 0;
                    for (let at = haystack.indexOf(needle); at >= 0; at = haystack.indexOf(needle, at + needle.length))
                        found++;
                    return found;
                },
                unselect: () => getSelection()?.removeAllRanges(),
            };
        })();
        """
}

// The words of the site's script, `site`, answered as `answer` answers them, to a web page held weakly. A frame's word
// is its own origin's.
@MainActor
final class WebTabSiteHandler: NSObject, WKScriptMessageHandlerWithReply {
    // MARK: - Property
    private let answer: @MainActor (_ origin: String, _ body: [String: Any]) async -> Any?

    // MARK: - Initializer
    init(answer: @escaping @MainActor (_ origin: String, _ body: [String: Any]) async -> Any?) {
        self.answer = answer
    }

    // MARK: - Public
    func userContentController(
        _ controller: WKUserContentController,
        didReceive message: WKScriptMessage,
        replyHandler: @escaping @MainActor @Sendable (Any?, String?) -> Void
    ) {
        guard let body = message.body as? [String: Any] else { return replyHandler(nil, nil) }
        let origin = message.frameInfo.securityOrigin
        let port = origin.port == 0 ? "" : ":\(origin.port)"
        let site = Site.origin(of: "\(origin.protocol)://\(origin.host)\(port)")
        Task { @MainActor in
            replyHandler(await answer(site, body) ?? NSNull(), nil)
        }
    }
}

// The script's words, to a web page held weakly, as the content controller holds its handler.
@MainActor
final class WebTabScriptHandler: NSObject, WKScriptMessageHandler {
    // MARK: - Property
    private let heard: @MainActor ([String: Any]) -> Void

    // MARK: - Initializer
    init(heard: @escaping @MainActor ([String: Any]) -> Void) {
        self.heard = heard
    }

    // MARK: - Public
    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let body = message.body as? [String: Any] else { return }
        heard(body)
    }
}
