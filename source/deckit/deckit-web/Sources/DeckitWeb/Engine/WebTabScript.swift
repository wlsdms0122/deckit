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
// and drops the selection (`__deckit.unselect()`).
@MainActor
enum WebTabScript {
    // MARK: - Property
    static let world = WKContentWorld.world(name: "deckit")
    static let handler = "deckit"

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
