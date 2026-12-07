//
//  WebDownloads.swift
//  DeckitWeb
//
//  Created by JSilver on 12/3/26.
//

import WebKit
import Deck
import DeckitWire
import DeckitSystem

// The downloads mods' web pages start (deckit-shell/web/engine/download.js). Before one is saved, the mod's page
// showing it is asked (`saving`), and not once the page is gone; one saved is written to `folder` under the name the
// site gives it, made unique there. Each mod's are kept across runs, newest first, the last `limit` and any older one
// still under way, and stay the mod's whatever becomes of its page. The mod's running page is told of one at each
// change, and asks for its list and for one to be stopped, forgotten or opened in its app, by the id it was told.
@MainActor
final class WebDownloads {
    // MARK: - Property
    private typealias Web = Channels.WebEngine

    static let channels = [
        Web.downloads,
        Web.cancelDownload,
        Web.removeDownload,
        Web.openDownload,
        Web.save,
        Web.saving,
        Web.downloaded
    ]
    // The state's key: mod id -> its downloads, newest first.
    private static let key = "web-downloads"
    private static let limit = 100
    private static let quit = "Deckit quit before it finished."

    private let passage: Passage
    private let identity: Identity
    private let keeping: any WebKeeping
    private let folder: URL
    private let opening: Opening
    private var kept: [String: [JSONValue]] = [:]
    private var live: [ObjectIdentifier: WebDownload] = [:]
    // The files of the downloads under way.
    private var writing: Set<String> = []
    private var questions: [Int: SaveQuestion] = [:]
    private var asked = 0
    private var sequence = 0

    // MARK: - Initializer
    // A download a run before left under way failed as it quit.
    init(passage: Passage, identity: Identity, keeping: any WebKeeping, folder: URL, opening: Opening) {
        self.passage = passage
        self.identity = identity
        self.keeping = keeping
        self.folder = folder
        self.opening = opening
        if case let .object(mods) = keeping.read(Self.key) {
            for (mod, list) in mods {
                guard case let .array(downloads) = list else { continue }
                kept[mod.text] = downloads.map { download in
                    guard case var .object(fields) = download, fields["state"] == .string("downloading") else {
                        return download
                    }
                    fields["state"] = .string("failed")
                    fields["error"] = .string(Self.quit)
                    return .object(fields)
                }
            }
        }
        save()
        passage.declare(Self.channels)
        passage.answer(Web.downloads) { [weak self] _, page in
            guard let self else { return .array([]) }
            return .array(list(of: try identity.mod(from: page).id))
        }
        passage.answer(Web.cancelDownload) { [weak self] payload, page in
            guard let self else { return .null }
            underWay(try identity.mod(from: page).id, payload["id"]?.text ?? "")?.cancel()
            return .null
        }
        passage.answer(Web.removeDownload) { [weak self] payload, page in
            guard let self else { return .bool(false) }
            return .bool(remove(try identity.mod(from: page).id, payload["id"]?.text ?? ""))
        }
        passage.answer(Web.openDownload) { [weak self] payload, page in
            guard let self, let download = find(try identity.mod(from: page).id, payload["id"]?.text ?? ""),
                download["state"] == .string("finished"), let path = download["path"]?.text
            else {
                return .bool(false)
            }
            try await opening.open(URL(fileURLWithPath: path).absoluteString)
            return .bool(true)
        }
        passage.hear(Web.save) { [weak self] payload, page in
            guard let self, case let .number(ask) = payload["ask"], questions[Int(ask)]?.embedder === page else {
                return
            }
            settle(Int(ask), payload["save"] == .bool(true))
        }
    }

    // MARK: - Public
    // A download the web page `tab` started.
    func adopt(_ download: WKDownload, from tab: WebTab) {
        let adopted = WebDownload(download: download, mod: tab.mod, tab: tab.id, embedder: tab.embedder, owner: self)
        live[ObjectIdentifier(adopted)] = adopted
    }

    // Whether the mod `mod` keeps a download.
    func holds(_ mod: String) -> Bool {
        !list(of: mod).isEmpty
    }

    // Each of the mod's downloads forgotten, one under way stopped first.
    func forget(_ mod: String) {
        for download in live.values where download.mod == mod {
            download.forgotten = true
            download.cancel()
        }
        kept[mod] = nil
        save()
    }

    // The questions of the web page `tab` are answered no as it closes.
    func closed(_ tab: Int) {
        for (id, question) in questions where question.tab == tab { settle(id, false) }
    }

    // MARK: - Private
    // Whether the download is saved, as the mod's page showing it answers, and not once that page is gone.
    fileprivate func shouldSave(_ download: WebDownload, mimeType: String) async -> Bool {
        guard let embedder = download.embedder else { return false }
        asked += 1
        let ask = asked

        return await withCheckedContinuation { waiting in
            let off = identity.whenEnds(embedder) { [weak self] _ in self?.settle(ask, false) }
            questions[ask] = SaveQuestion(embedder: embedder, tab: download.tab, off: off, waiting: waiting)
            passage.tell(
                embedder,
                on: Web.saving,
                .object([
                    "id": .number(Double(download.tab)),
                    "ask": .number(Double(ask)),
                    "url": .string(download.url),
                    "name": .string(download.name),
                    "mimeType": .string(mimeType),
                    "expected": .number(download.expected)
                ])
            )
        }
    }

    // `name`, or `name (2)`, `name (3)` and on before its extension, whichever is neither a file nor one being written.
    fileprivate func pick(_ name: String) -> URL {
        let file = URL(fileURLWithPath: name)
        let stem = file.deletingPathExtension().lastPathComponent
        let suffix = file.pathExtension.isEmpty ? "" : ".\(file.pathExtension)"
        for count in 1... {
            let candidate = folder.appending(path: count == 1 ? name : "\(stem) (\(count))\(suffix)")
            if !writing.contains(candidate.path), !FileManager.default.fileExists(atPath: candidate.path) {
                writing.insert(candidate.path)
                return candidate
            }
        }
        return folder.appending(path: name)
    }

    // What became of the download, kept and told to the mod's running page, from the moment it has a file.
    fileprivate func downloaded(_ download: WebDownload) {
        if download.forgotten { return }
        var list = list(of: download.mod)
        let index = download.entry.flatMap { id in list.firstIndex { entry in entry.members?["id"]?.text == id } }
        var entry = index.flatMap { index in list[index].members } ?? [:]
        let changed = entry["state"] != .string(download.state)
        if download.entry == nil {
            sequence += 1
            let now = (Date().timeIntervalSince1970 * 1000).rounded()
            download.entry = "\(String(Int(now), radix: 36))-\(sequence)"
            entry = ["id": .string(download.entry ?? ""), "started": .number(now)]
        }
        entry.merge(download.fields) { _, new in new }
        if let index {
            list[index] = .object(entry)
        } else {
            // A record past the last `limit` goes once it ended: the limit is on what is kept, not what downloads.
            list = ([.object(entry)] + list).enumerated()
                .filter { index, kept in index < Self.limit || kept.members?["state"] == .string("downloading") }
                .map(\.element)
        }
        kept[download.mod] = list
        if changed { save() }
        if let page = identity.page(of: download.mod) {
            passage.tell(page, on: Web.downloaded, .object(entry))
        }
    }

    fileprivate func ended(_ download: WebDownload) {
        live[ObjectIdentifier(download)] = nil
        writing.remove(download.path)
    }

    private func list(of mod: String) -> [JSONValue] {
        kept[mod] ?? []
    }

    private func find(_ mod: String, _ id: String) -> [JSONName: JSONValue]? {
        list(of: mod).lazy.compactMap(\.members).first { download in download["id"]?.text == id }
    }

    // The mod's download `id` while it is under way.
    private func underWay(_ mod: String, _ id: String) -> WebDownload? {
        live.values.first { download in download.mod == mod && download.entry == id }
    }

    // Forgotten, and stopped first while it is under way: whether there was one.
    private func remove(_ mod: String, _ id: String) -> Bool {
        guard find(mod, id) != nil else { return false }
        if let download = underWay(mod, id) {
            download.forgotten = true
            download.cancel()
        }
        kept[mod] = list(of: mod).filter { download in download.members?["id"]?.text != id }
        save()

        return true
    }

    private func settle(_ id: Int, _ save: Bool) {
        guard let question = questions.removeValue(forKey: id) else { return }
        question.off()
        question.waiting.resume(returning: save)
    }

    private func save() {
        keeping.write(Self.key, .object(Dictionary(uniqueKeysWithValues: kept.map { mod, list in
            (JSONName(mod), JSONValue.array(list))
        })))
    }
}

// A download under way, as WebKit tells it: `state` one of `downloading`, `finished`, `failed` or `cancelled`, and
// `expected` -1 while it is not known. It is told from the moment it has a file, and one that fails before it is asked
// about, named for its address, once.
@MainActor
private final class WebDownload: NSObject {
    // MARK: - Property
    // How often what it received is told, while it downloads.
    private static let interval: TimeInterval = 0.25

    let mod: String
    let tab: Int
    weak var embedder: (any Page)?
    // The id of its record, once it is kept.
    var entry: String?
    // Stopped as it is forgotten: what it tells from then on is not kept.
    var forgotten = false
    private(set) var url: String
    private(set) var name = ""
    private(set) var path = ""
    private(set) var state = "downloading"
    private(set) var expected: Double = -1
    private var received: Double = 0
    private var error = ""
    private var questioned = false
    private let download: WKDownload
    private weak var owner: WebDownloads?
    private var timer: Timer?

    // MARK: - Initializer
    init(download: WKDownload, mod: String, tab: Int, embedder: (any Page)?, owner: WebDownloads) {
        self.download = download
        self.mod = mod
        self.tab = tab
        self.embedder = embedder
        self.owner = owner
        url = download.originalRequest?.url?.absoluteString ?? ""
        super.init()
        download.delegate = self
    }

    // MARK: - Public
    var fields: [JSONName: JSONValue] {
        [
            "url": .string(url),
            "name": .string(name),
            "path": .string(path),
            "state": .string(state),
            "received": .number(received),
            "expected": .number(expected),
            "error": .string(error)
        ]
    }

    func cancel() {
        download.cancel { _ in }
    }

    // MARK: - Private
    private func tell() {
        guard !path.isEmpty else { return }
        owner?.downloaded(self)
    }

    private func measure() {
        let progress = download.progress
        received = Double(progress.completedUnitCount)
        if progress.totalUnitCount >= 0 { expected = Double(progress.totalUnitCount) }
    }

    // Told while what it received changed.
    private func poll() {
        let before = (received, expected)
        measure()
        if before != (received, expected) { tell() }
    }

    private func end(_ state: String, error: String = "") {
        timer?.invalidate()
        timer = nil
        measure()
        self.state = state
        self.error = error
    }

    // The site's name as a file of the folder.
    private static func file(_ suggested: String) -> String {
        let name = URL(fileURLWithPath: suggested).lastPathComponent.replacing(/^\.+/, with: "")
        return name.isEmpty || suggested.isEmpty ? "download" : name
    }
}

extension WebDownload: WKDownloadDelegate {
    // Answered whatever fails, as WebKit waits on it; one that failed while it was asked is not written.
    func download(
        _ download: WKDownload,
        decideDestinationUsing response: URLResponse,
        suggestedFilename: String,
        completionHandler: @escaping @MainActor @Sendable (URL?) -> Void
    ) {
        questioned = true
        url = download.originalRequest?.url?.absoluteString ?? response.url?.absoluteString ?? url
        expected = Double(response.expectedContentLength)
        name = Self.file(suggestedFilename)
        let mimeType = response.mimeType ?? ""
        Task { @MainActor in
            guard let owner, await owner.shouldSave(self, mimeType: mimeType), state == "downloading" else {
                return completionHandler(nil)
            }
            let file = owner.pick(name)
            path = file.path
            name = file.lastPathComponent
            completionHandler(file)
            timer = Timer.scheduledTimer(withTimeInterval: Self.interval, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.poll() }
            }
            tell()
        }
    }

    func downloadDidFinish(_ download: WKDownload) {
        end("finished")
        tell()
        owner?.ended(self)
    }

    func download(_ download: WKDownload, didFailWithError error: any Error, resumeData: Data?) {
        let error = error as NSError
        let cancelled = error.domain == NSURLErrorDomain && error.code == NSURLErrorCancelled
        end(cancelled ? "cancelled" : "failed", error: cancelled ? "" : error.localizedDescription)
        if !questioned, !cancelled {
            name = Self.file(URL(string: url)?.path(percentEncoded: false) ?? "")
            owner?.downloaded(self)
        } else {
            tell()
        }
        owner?.ended(self)
    }
}

// The mod's page `embedder` showing the web page `tab` asked whether to save a download, and what waits for it.
@MainActor
private struct SaveQuestion {
    weak var embedder: (any Page)?
    let tab: Int
    let off: () -> Void
    let waiting: CheckedContinuation<Bool, Never>
}

extension JSONValue {
    fileprivate var text: String? {
        if case let .string(text) = self { return text }
        return nil
    }

    fileprivate var members: [JSONName: JSONValue]? {
        if case let .object(members) = self { return members }
        return nil
    }
}
