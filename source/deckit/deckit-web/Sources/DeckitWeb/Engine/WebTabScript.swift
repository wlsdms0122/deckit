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
// and drops the selection (`__deckit.unselect()`). In the page's own world, in every frame and in each frame a page
// reaches by its element, `site` is the page's Notification, clipboard, clipboard commands and taking of the screen,
// each call a word said as an event under `channel` on the document the script started in. In deckit's world, in
// every frame, `relay` takes each and hands it the handler `site`, whose answer it says back under
// `${channel}:answer`; what is said before it listens is said again as it says `${channel}:relay`. The page's world
// has no handler of deckit's. What a document has as it starts is `held`:
// for each name, true where every site has it, else the origins that have it. A document's `permission` starts
// `granted` where it has `notifications`; one that starts `default` waits for its site to be let have them
// (`{ op: "news" }`, true once it is). The commands `copy` and `cut` answer false where it has no `clipboard-write`,
// and `paste` where it has no `clipboard-read`. `getDisplayMedia`, there where the engine gives no `mediaDevices`
// too, is refused with InvalidStateError without a user activation, else asked (`{ op: "display" }`, true where it
// may) and the engine's own called on a yes, NotSupportedError where it has none. The other words: a notification
// shown (`{ op: "show", title, body, silent }`, its number or false), the click of one (`{ op: "click", notification
// }`, true once clicked), notifications asked for (`{ op: "request" }`), the clipboard's text read (`{ op: "read" }`,
// null where refused) and written (`{ op: "write", text }`, whether it was).
@MainActor
enum WebTabScript {
    static let world = WKContentWorld.world(name: "deckit")
    static let handler = "deckit"
    static let siteHandler = "site"
    private static let channel = "deckit-" + UUID().uuidString

    static func site(held: String) -> String {
        """
        (() => {
            const held = \(held);
            const apply = Reflect.apply;
            const dispatch = EventTarget.prototype.dispatchEvent;
            const listen = EventTarget.prototype.addEventListener;
            const Custom = CustomEvent;
            const Pending = Promise;
            const parse = JSON.parse;
            const write = JSON.stringify;
            const channel = '\(channel)';
            const unheard = [];
            const waiting = new Map();
            let count = 0;
            const say = (word) => {
                if (apply(dispatch, document, [new Custom(channel, { detail: word, cancelable: true })]))
                    unheard.push(word);
            };
            apply(listen, document, [`${channel}:relay`, () => unheard.splice(0).forEach(say)]);
            apply(listen, document, [`${channel}:answer`, (event) => {
                const { id, answer } = parse(event.detail);
                const take = waiting.get(id);
                if (!take) return;
                waiting.delete(id);
                take(answer);
            }]);
            const ask = (word) => new Pending((take) => {
                const id = ++count;
                waiting.set(id, take);
                say(write({ ...word, id }));
            });
            const install = (window) => {
                try {
                    if (window.__deckitSite) return;
                } catch {
                    return;
                }
                Object.defineProperty(window, '__deckitSite', { value: true });
                const has = (name) =>
                    held[name] === true || (Array.isArray(held[name]) && held[name].includes(window.origin));
                const needs = { copy: 'clipboard-write', cut: 'clipboard-write', paste: 'clipboard-read' };
                const command = window.Document.prototype.execCommand;
                Object.defineProperty(window.Document.prototype, 'execCommand', {
                    value: function (name, ...rest) {
                        const need = needs[String(name).toLowerCase()];
                        return need && !has(need) ? false : command.call(this, name, ...rest);
                    },
                    writable: true, configurable: true,
                });
                for (const kind of [window.HTMLIFrameElement, window.HTMLFrameElement]) {
                    const reach = Object.getOwnPropertyDescriptor(kind.prototype, 'contentWindow').get;
                    for (const name of ['contentWindow', 'contentDocument']) {
                        const own = Object.getOwnPropertyDescriptor(kind.prototype, name);
                        Object.defineProperty(kind.prototype, name, {
                            ...own,
                            get() {
                                const frame = reach.call(this);
                                if (frame) install(frame);
                                return own.get.call(this);
                            },
                        });
                    }
                }
                let permission = has('notifications') ? 'granted' : 'default';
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
                            const clicked = await ask({ op: 'click', notification });
                            if (clicked === true && live.has(this)) fire(this, 'click');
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
                Object.defineProperty(window, 'Notification', {
                    value: Notification, writable: true, configurable: true,
                });
                if (permission === 'default')
                    ask({ op: 'news' }).then((granted) => {
                        if (permission === 'default' && granted === true) permission = 'granted';
                    });
                const permissions = window.navigator.permissions;
                if (permissions && typeof permissions.query === 'function') {
                    const query = permissions.query.bind(permissions);
                    permissions.query = (about) => about && about.name === 'notifications'
                        ? Promise.resolve(Object.assign(new EventTarget(), {
                            name: 'notifications', onchange: null,
                            state: permission === 'default' ? 'prompt' : permission,
                        }))
                        : query(about);
                }
                const devices = window.MediaDevices?.prototype;
                const activation = window.navigator.userActivation;
                const active =
                    activation && Object.getOwnPropertyDescriptor(Object.getPrototypeOf(activation), 'isActive');
                if (devices) {
                    const own = window.navigator.mediaDevices;
                    const display = devices.getDisplayMedia;
                    if (!own)
                        Object.defineProperty(window.navigator, 'mediaDevices', {
                            value: Object.create(devices), enumerable: true, configurable: true,
                        });
                    Object.defineProperty(devices, 'getDisplayMedia', {
                        value: function (...rest) {
                            if (!active?.get?.call(activation))
                                return Promise.reject(
                                    new DOMException('getDisplayMedia needs a user activation', 'InvalidStateError')
                                );
                            return ask({ op: 'display' }).then((yes) => {
                                if (yes !== true)
                                    throw new DOMException('The site may not take the screen', 'NotAllowedError');
                                if (!own || !display) throw new DOMException('No screen to take', 'NotSupportedError');
                                return display.apply(this, rest);
                            });
                        },
                        writable: true, configurable: true,
                    });
                }
                const clipboard = window.navigator.clipboard;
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
            };
            install(window);
        })();
        """
    }

    static let relay = """
        (() => {
            if (window.__deckitRelay) return;
            Object.defineProperty(window, '__deckitRelay', { value: true });
            const channel = '\(channel)';
            const site = window.webkit.messageHandlers.\(siteHandler);
            document.addEventListener(channel, (event) => {
                if (typeof event.detail !== 'string') return;
                event.preventDefault();
                const { id, ...word } = JSON.parse(event.detail);
                const back = (answer) => document.dispatchEvent(
                    new CustomEvent(`${channel}:answer`, { detail: JSON.stringify({ id, answer }) })
                );
                site.postMessage(word).then(back, () => {});
            });
            document.dispatchEvent(new CustomEvent(`${channel}:relay`));
        })();
        """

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
