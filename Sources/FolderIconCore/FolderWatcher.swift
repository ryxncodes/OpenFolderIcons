import CoreServices
import Foundation

public final class FolderWatcher {
    public typealias ChangeHandler = ([URL]) -> Void

    private let paths: [String]
    private let onChange: ChangeHandler
    private var stream: FSEventStreamRef?

    public init(paths: [String], onChange: @escaping ChangeHandler) {
        self.paths = paths
        self.onChange = onChange
    }

    deinit {
        stop()
    }

    public func start() {
        stop()
        guard !paths.isEmpty else { return }

        var context = FSEventStreamContext(
            version: 0,
            info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil,
            release: nil,
            copyDescription: nil
        )

        stream = FSEventStreamCreate(
            nil,
            { _, info, eventCount, eventPaths, _, _ in
                guard let info else { return }
                let watcher = Unmanaged<FolderWatcher>.fromOpaque(info).takeUnretainedValue()
                let paths = unsafeBitCast(eventPaths, to: NSArray.self) as? [String] ?? []
                watcher.onChange(paths.prefix(eventCount).map(URL.init(fileURLWithPath:)))
            },
            &context,
            paths as CFArray,
            FSEventStreamEventId(kFSEventStreamEventIdSinceNow),
            1.0,
            UInt32(kFSEventStreamCreateFlagFileEvents | kFSEventStreamCreateFlagUseCFTypes)
        )

        guard let stream else { return }
        FSEventStreamSetDispatchQueue(stream, DispatchQueue.main)
        FSEventStreamStart(stream)
    }

    public func stop() {
        guard let stream else { return }
        FSEventStreamStop(stream)
        FSEventStreamInvalidate(stream)
        FSEventStreamRelease(stream)
        self.stream = nil
    }
}
