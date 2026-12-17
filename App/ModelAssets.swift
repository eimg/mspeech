import CryptoKit
import Foundation
import SwiftUI

struct SpeechModel: Codable, Hashable {
    let repositoryID: String
    var name: String {
        if self == .nara { return "Nara SAR" }
        if self == .english { return "MyanmarTranslator 210M Pro" }
        return repositoryID.split(separator: "/").last.map(String.init) ?? repositoryID
    }
    static let english = Self(repositoryID: "freococo/MyanmarTranslator-210M-Pro")
    static let raj = Self(repositoryID: "aungzaythant/Raj-0.6B")
    static let nara = Self(repositoryID: "YeeNyunn/nara-sar")
}

struct ModelFiles {
    let model: SpeechModel
    let directory: URL

    func openRaj() throws -> RajRecognizer {
        try RajRecognizer(model: directory.appendingPathComponent("Raj-0.6B-Q8_0.gguf").path,
                          projector: directory.appendingPathComponent("mmproj-Raj-0.6B-Q8_0.gguf").path)
    }

    func validate() throws {
        if model == .english { _ = try EnglishTranslator(directory: directory.path) }
        else if model == .nara { _ = try NaraRecognizer(directory: directory.path) }
        else { _ = try openRaj() }
    }
}

struct ModelPack {
    let model: SpeechModel
    let key: String
    let revision: String
    let assets: [ModelAsset]
    var downloadBytes: Int64 { assets.reduce(0) { $0 + $1.bytes } }
    var sizeLabel: String { downloadBytes.formatted(.byteCount(style: .decimal, allowedUnits: [.mb])) }
    var source: URL {
        if packedEnglish { return TranslationPack.base }
        return URL(string: "https://huggingface.co/\(model.repositoryID)/resolve/\(revision)/")!
    }
    var packedEnglish: Bool { model == .english && assets.last?.name == "model.q10" }
    var sessionID: String { "com.eimg.burmesespeech.\(key.lowercased())-download.v1" }

    static let english = Self(model: .english, key: "English", revision: TranslationModel.revision,
                              assets: TranslationPack.assets.map { ModelAsset(path: $0.name, bytes: $0.bytes, sha256: $0.sha256) })
    static let legacyEnglish = Self(model: .english, key: "English", revision: TranslationModel.revision,
                              assets: TranslationModel.assets.map { ModelAsset(path: $0.name, bytes: $0.bytes, sha256: $0.sha256) })
    static let raj = Self(model: .raj, key: "Raj", revision: "0cfeee59d7d9145aef1669d3691145dd39418d29", assets: [
        ModelAsset(path: "gguf/Raj-0.6B-Q8_0.gguf", bytes: 639_442_816,
                   sha256: "eb8b09623dcd0e6d135c7f119e8504b66edbeeacd5f961c014ac76974fc3b70a"),
        ModelAsset(path: "gguf/mmproj-Raj-0.6B-Q8_0.gguf", bytes: 207_941_216,
                   sha256: "a940a9645e849d1456c0c6e6297e902907794d8422014759f3d28593904fcab9")
    ])
    static let nara = Self(model: .nara, key: "Nara", revision: "d3c838894d9be4f4e8195a7abccaf00ebeb407ef", assets: [
        ModelAsset(path: "onnx/acoustic.onnx", bytes: 365_906_429,
                   sha256: "f16c6e4bc3274699004bef99af18bb4be08add6ec7d8b0a036fa48210cdab058"),
        ModelAsset(path: "language.lm", bytes: 83_704_940,
                   sha256: "a3d35159009285b32973acbfea40ebc1dd03df71032b83119217f255d4ce3558"),
        ModelAsset(path: "sar.json", bytes: 185_781,
                   sha256: "2ccd3f72f3db378ec2a2749d99ed8e28e532a356d8ed0ab634c2962f75852571")
    ])
}

struct ModelAsset {
    let path: String
    let bytes: Int64
    let sha256: String
    var name: String { (path as NSString).lastPathComponent }

    func hasExpectedSize(at file: URL) -> Bool {
        let attributes = try? FileManager.default.attributesOfItem(atPath: file.path)
        return attributes?[.type] as? FileAttributeType == .typeRegular
            && (attributes?[.size] as? NSNumber)?.int64Value == bytes
    }

    func verify(_ file: URL) throws {
        guard hasExpectedSize(at: file) else { throw URLError(.cannotDecodeContentData) }
        let handle = try FileHandle(forReadingFrom: file)
        defer { try? handle.close() }
        var hash = SHA256()
        while let chunk = try handle.read(upToCount: 1 << 20), !chunk.isEmpty {
            try Task.checkCancellation()
            hash.update(data: chunk)
        }
        guard hash.finalize().map({ String(format: "%02x", $0) }).joined() == sha256 else {
            throw URLError(.cannotDecodeContentData)
        }
    }
}

// Delegate callbacks run on the main queue. Downloaded files are moved out of
// URLSession's temporary directory before returning, then verified off that queue.
@MainActor
final class ModelAssets: NSObject, ObservableObject, @preconcurrency URLSessionDownloadDelegate {
    static let raj = ModelAssets(pack: .raj)
    static let nara = ModelAssets(pack: .nara)
    static let english = ModelAssets(pack: .english)
    static var speech: [ModelAssets] { [nara, raj] }
    static var all: [ModelAssets] { speech + [english] }
    private let requestedPack: ModelPack
    // Pre-upgrade background tasks still refer to the original, full-size weights.
    var pack: ModelPack {
        if requestedPack.packedEnglish, let request, !request.hasPrefix(TranslationPack.version + "-") {
            return .legacyEnglish
        }
        return requestedPack
    }
    enum State: Equatable { case absent, downloading, paused, checking, ready, failed(String) }

    @Published private(set) var state: State = .absent
    @Published private(set) var downloadedBytes: Int64 = 0
    var progress: Double { Double(downloadedBytes) / Double(pack.downloadBytes) }
    @Published private(set) var removalFailure: String?

    private let defaults: UserDefaults
    private let sourceOverride: URL?
    private let sessionIdentifier: String
    private var requestKey: String { pack.key + ".downloadRequest.v1" }
    private var pausedKey: String { pack.key + ".pausedBytes.v1" }
    private let sharedModel: TranslationModel?
    private let directory: URL
    private var request: String?
    private var verifiedAssets: Set<String> = []
    private var validation: Task<Void, Never>?
    private var activeDownload: URLSessionDownloadTask?
    private var finishedDeliveringEvents = false
    private var backgroundCompletion: (() -> Void)?
    private lazy var session: URLSession = {
        let configuration = URLSessionConfiguration.background(withIdentifier: sessionIdentifier)
        configuration.sessionSendsLaunchEvents = true
        configuration.isDiscretionary = false
        configuration.timeoutIntervalForResource = 7 * 24 * 3600
        return URLSession(configuration: configuration, delegate: self, delegateQueue: .main)
    }()

    private func file(_ asset: ModelAsset) -> URL { directory.appendingPathComponent(asset.name) }
    private var marker: URL { directory.appendingPathComponent("ready") }
    private var hasVerifiedPack: Bool {
        if pack.model == .english { return TranslationModel.complete(directory) }
        let attributes = try? FileManager.default.attributesOfItem(atPath: marker.path)
        return attributes?[.type] as? FileAttributeType == .typeRegular
            && pack.assets.allSatisfy { $0.hasExpectedSize(at: file($0)) }
    }
    private var files: ModelFiles { ModelFiles(model: pack.model, directory: directory) }
    var installedFiles: ModelFiles? {
        if let sharedModel {
            if sharedModel.installed { return ModelFiles(model: .english, directory: sharedModel.directory) }
            if !TranslationModel.complete(directory) { return nil }
        }
        return state == .ready ? files : nil
    }

    // A ready marker is written only after checksums and native model validation.
    // A failed migration leaves the private model usable and can be retried.
    func refreshSharedModel() {
        guard let sharedModel else { return }
        if request != nil {
            // MBoard may have published the pack while this download was paused.
            if sharedModel.installed { cancelDownload() }
            return
        }
        let local = TranslationModel.complete(directory)
        if local { try? sharedModel.publish(from: directory) }
        if sharedModel.installed || TranslationModel.complete(directory) {
            if state != .ready { state = .ready }
        } else if state == .ready {
            removalFailure = nil
            state = .absent
        }
    }

    init(pack: ModelPack, source: URL? = nil, directory: URL? = nil,
         defaults: UserDefaults = .standard, sessionIdentifier: String? = nil,
         sharedEnglish: TranslationModel? = nil) {
        self.sharedModel = pack.model == .english ? (directory == nil ? .shared : sharedEnglish) : nil
        requestedPack = pack
        sourceOverride = source
        self.directory = directory ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(pack.key + "/" + pack.revision, isDirectory: true)
        self.defaults = defaults
        self.sessionIdentifier = sessionIdentifier ?? pack.sessionID
        super.init()
        if let saved = defaults.string(forKey: requestKey), sharedModel?.installed == true,
           !TranslationModel.complete(self.directory) {
            // Discard a superseded private transfer without removing MBoard's installed pack.
            request = saved
            cancelDownload()
            return
        }
        refreshSharedModel()
        if state == .ready || hasVerifiedPack {
            state = .ready
            endRequest()
        } else if let saved = defaults.string(forKey: requestKey) {
            request = saved
            if let bytes = defaults.object(forKey: pausedKey) as? NSNumber {
                downloadedBytes = min(self.pack.downloadBytes, max(0, bytes.int64Value))
                state = .paused
            } else {
                state = .downloading
            }
            do {
                try prepareDownloadDirectory()
                restore(saved)
            } catch { fail(error) }
        } else if FileManager.default.fileExists(atPath: self.directory.path) {
            state = .failed("Download incomplete.")
        }
    }

    private func restore(_ id: String) {
        Task {
            let tasks = await session.allTasks
            guard request == id, activeDownload == nil, validation == nil else { return }
            if let task = tasks.compactMap({ $0 as? URLSessionDownloadTask }).first(where: {
                $0.taskDescription?.hasPrefix(id + "/") == true && $0.state != .completed
            }) {
                activeDownload = task
                if state == .paused {
                    if task.state == .running { task.suspend() }
                } else {
                    if let asset = asset(for: task) { updateProgress(task.countOfBytesReceived, for: asset) }
                    if task.state == .suspended { task.resume() }
                }
            } else if state != .paused { advance(id) }
        }
    }

    func handleBackgroundEvents(_ completion: @escaping () -> Void) {
        backgroundCompletion = completion
        _ = session
        finishBackgroundDeliveryIfPossible()
    }

    func download() {
        refreshSharedModel()
        guard request == nil, state != .ready else { return }
        do {
            try prepareDownloadDirectory()
            let id = (pack.packedEnglish ? TranslationPack.version + "-" : "") + UUID().uuidString
            defaults.removeObject(forKey: pausedKey)
            defaults.set(id, forKey: requestKey)
            request = id
            advance(id)
        } catch { fail(error) }
    }

    private func prepareDownloadDirectory() throws {
        var folder = directory
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        // A repair can restore the expected sizes before every checksum and the
        // native model have been checked. A relaunch must not trust the old marker.
        if FileManager.default.fileExists(atPath: marker.path) {
            try FileManager.default.removeItem(at: marker)
        }
        if pack.packedEnglish {
            // An interrupted expansion can otherwise consume the space needed to retry.
            for name in ["expanding", TranslationModel.assets[1].name] {
                let partial = folder.appendingPathComponent(name)
                if FileManager.default.fileExists(atPath: partial.path) { try FileManager.default.removeItem(at: partial) }
            }
        }
        var metadata = URLResourceValues()
        metadata.isExcludedFromBackup = true
        try folder.setResourceValues(metadata)
    }

    func pauseDownload() {
        guard state == .downloading else { return }
        defaults.set(downloadedBytes, forKey: pausedKey)
        state = .paused
        activeDownload?.suspend()
    }

    func resumeDownload() {
        refreshSharedModel()
        guard state == .paused, let id = request else { return }
        defaults.removeObject(forKey: pausedKey)
        state = .downloading
        if let activeDownload { activeDownload.resume() }
        else { restore(id) }
    }

    private func advance(_ id: String) {
        guard request == id else { return }
        if pack.packedEnglish {
            let remaining = pack.assets.filter { !verifiedAssets.contains($0.name) && !$0.hasExpectedSize(at: file($0)) }
                .reduce(Int64(0)) { $0 + $1.bytes }
            if let space = try? directory.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey]),
               let capacity = space.volumeAvailableCapacityForImportantUsage,
               capacity < remaining + TranslationModel.assets[1].bytes {
                fail(CocoaError(.fileWriteOutOfSpace))
                return
            }
        }
        for asset in pack.assets where !verifiedAssets.contains(asset.name) {
            let destination = file(asset)
            let pending = destination.appendingPathExtension("pending")
            if FileManager.default.fileExists(atPath: pending.path) {
                verify(asset, at: pending, id: id)
                return
            }
            if FileManager.default.fileExists(atPath: destination.path) {
                verify(asset, at: destination, id: id)
                return
            }
            state = .downloading
            updateProgress(0, for: asset)
            let resume = destination.appendingPathExtension("resume")
            let task: URLSessionDownloadTask
            if let data = try? Data(contentsOf: resume) {
                task = session.downloadTask(withResumeData: data)
                try? FileManager.default.removeItem(at: resume)
            } else { task = session.downloadTask(with: (sourceOverride ?? pack.source).appendingPathComponent(asset.path)) }
            task.taskDescription = id + "/" + asset.name
            activeDownload = task
            task.resume()
            finishBackgroundDeliveryIfPossible()
            return
        }
        // Share the inference actor so validation and a manual pass never load two optional models at once.
        state = .checking
        let pair = files
        validation = Task {
            do {
                if pack.packedEnglish {
                    try await TranslationPack.unpack(in: directory)
                    guard request == id else { return }
                }
                try await OptionalTranscriber.shared.validate(pair)
                guard request == id else { return }
                try Data().write(to: marker, options: .atomic)
                if pack.packedEnglish { try? FileManager.default.removeItem(at: file(pack.assets[1])) }
                validation = nil
                endRequest()
                downloadedBytes = pack.downloadBytes
                state = .ready
                refreshSharedModel()
                finishBackgroundDeliveryIfPossible()
            } catch { if request == id { fail(error) } }
        }
    }

    private func verify(_ asset: ModelAsset, at candidate: URL, id: String) {
        state = .checking
        let destination = file(asset)
        validation = Task {
            let check = Task.detached(priority: .utility) { try asset.verify(candidate) }
            do {
                try await withTaskCancellationHandler { try await check.value } onCancel: { check.cancel() }
                guard request == id else { return }
                if candidate != destination {
                    if FileManager.default.fileExists(atPath: destination.path) {
                        try FileManager.default.removeItem(at: destination)
                    }
                    try FileManager.default.moveItem(at: candidate, to: destination)
                }
                verifiedAssets.insert(asset.name)
                validation = nil
                advance(id)
            } catch {
                guard request == id else { return }
                if (error as? URLError)?.code == .cannotDecodeContentData {
                    do { try FileManager.default.removeItem(at: candidate) }
                    catch { fail(error); return }
                    if candidate == destination {
                        validation = nil
                        advance(id)
                        return
                    }
                }
                fail(error)
            }
        }
    }

    private func asset(for task: URLSessionTask) -> ModelAsset? {
        guard let request else { return nil }
        return pack.assets.first { task.taskDescription == request + "/" + $0.name }
    }

    private func updateProgress(_ current: Int64, for asset: ModelAsset) {
        // Files download in order. After relaunch the in-memory verification set is empty.
        let previous = pack.assets.prefix { $0.name != asset.name }.reduce(Int64(0)) { $0 + $1.bytes }
        downloadedBytes = previous + min(asset.bytes, max(0, current))
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask,
                    didWriteData bytesWritten: Int64, totalBytesWritten: Int64, totalBytesExpectedToWrite: Int64) {
        guard state == .downloading, let asset = asset(for: downloadTask) else { return }
        updateProgress(totalBytesWritten, for: asset)
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let asset = asset(for: downloadTask), let id = request else { return }
        activeDownload = nil
        do {
            guard let http = downloadTask.response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw URLError(.badServerResponse)
            }
            let pending = file(asset).appendingPathExtension("pending")
            try? FileManager.default.removeItem(at: pending)
            try FileManager.default.moveItem(at: location, to: pending)
            // A completion queued before Pause must not start the next asset.
            guard state != .paused else { return }
            verify(asset, at: pending, id: id)
        } catch { fail(error) }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error = error as NSError?, let asset = asset(for: task) else { return }
        if let resume = error.userInfo[NSURLSessionDownloadTaskResumeData] as? Data {
            try? resume.write(to: file(asset).appendingPathExtension("resume"), options: .atomic)
        }
        if state == .paused {
            activeDownload = nil
            return
        }
        fail(error)
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        finishedDeliveringEvents = true
        finishBackgroundDeliveryIfPossible()
    }

    private func finishBackgroundDeliveryIfPossible() {
        guard finishedDeliveringEvents, let completion = backgroundCompletion, validation == nil else { return }
        finishedDeliveringEvents = false
        backgroundCompletion = nil
        completion()
    }

    private func endRequest() {
        request = nil
        verifiedAssets.removeAll()
        activeDownload = nil
        defaults.removeObject(forKey: requestKey)
        defaults.removeObject(forKey: pausedKey)
    }

    private func fail(_ error: Error) {
        endRequest()
        validation = nil
        if (error as? CocoaError)?.code == .fileWriteOutOfSpace, pack.packedEnglish {
            state = .failed("Free up space for the download and the 424 MB installed model, then try again.")
        } else { state = .failed(error.localizedDescription) }
        finishBackgroundDeliveryIfPossible()
    }

    func cancelDownload() {
        // A late tap on Cancel must never delete a newly published shared pack.
        guard request != nil else { return }
        remove()
    }

    func remove(ifStill expected: State? = nil) {
        // MBoard may have published a shared model while a Remove Download
        // confirmation for a failed private transfer was on screen.
        if let expected, state != expected { return }
        removalFailure = nil
        let removeShared = state == .ready
        let id = request
        let task = activeDownload
        endRequest()
        task?.cancel()
        // Cancellation can precede reconnection to a system-owned background task.
        if task == nil, let id {
            Task {
                for pending in await session.allTasks where pending.taskDescription?.hasPrefix(id + "/") == true {
                    pending.cancel()
                }
            }
        }
        validation?.cancel()
        validation = nil
        do {
            if FileManager.default.fileExists(atPath: directory.path) { try FileManager.default.removeItem(at: directory) }
            if removeShared { try sharedModel?.remove() }
            downloadedBytes = 0
            state = .absent
            refreshSharedModel()
            finishBackgroundDeliveryIfPossible()
        } catch {
            if removeShared, let sharedModel, sharedModel.installed || TranslationModel.complete(directory) {
                removalFailure = "Couldn’t remove the model. " + error.localizedDescription
                finishBackgroundDeliveryIfPossible()
            } else { fail(error) }
        }
    }
}
