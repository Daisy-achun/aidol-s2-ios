import AVFoundation
import ImageIO
import SwiftUI
import UIKit

enum WebAssets {
    private static let cache = NSCache<NSString, UIImage>()
    private static let remoteCache = NSCache<NSString, UIImage>()

    static func imagesetName(_ webPath: String) -> String {
        var path = webPath.split(separator: "?").first.map(String.init) ?? webPath
        if path.hasPrefix("/") { path.removeFirst() }
        if path.hasPrefix("src/assets/") {
            path = "src-assets/" + path.dropFirst("src/assets/".count)
        }
        let url = URL(fileURLWithPath: path)
        let stem = url.deletingPathExtension().lastPathComponent
        let parent = url.deletingLastPathComponent().path
        if parent.isEmpty || parent == "/" || parent == "." { return stem }
        return parent.replacingOccurrences(of: "/", with: "__") + "__" + stem
    }

    static func bundleURL(_ webPath: String) -> URL? {
        var path = webPath.split(separator: "?").first.map(String.init) ?? webPath
        if path.hasPrefix("/") { path.removeFirst() }
        if path.hasPrefix("src/assets/") {
            path = "src-assets/" + path.dropFirst("src/assets/".count)
        }
        let url = URL(fileURLWithPath: path)
        let name = url.deletingPathExtension().lastPathComponent
        let ext = url.pathExtension
        let dir = url.deletingLastPathComponent().path
        let subs: [String?] = [
            dir.isEmpty ? "WebMedia" : "WebMedia/\(dir)",
            "WebMedia",
            dir.isEmpty ? nil : dir,
            nil,
        ]
        for sub in subs {
            if let found = Bundle.main.url(forResource: name, withExtension: ext.isEmpty ? nil : ext, subdirectory: sub) {
                return found
            }
        }
        return nil
    }

    static func image(_ webPath: String) -> UIImage? {
        let key = webPath as NSString
        if let cached = cache.object(forKey: key) { return cached }
        if let catalog = UIImage(named: imagesetName(webPath)) {
            cache.setObject(catalog, forKey: key)
            return catalog
        }
        if let url = bundleURL(webPath), let image = UIImage(contentsOfFile: url.path) {
            cache.setObject(image, forKey: key)
            return image
        }
        return nil
    }

    static func animatedImage(_ webPath: String) -> UIImage? {
        let key = ("anim:" + webPath) as NSString
        if let cached = cache.object(forKey: key) { return cached }
        guard let url = bundleURL(webPath), let data = try? Data(contentsOf: url) else { return image(webPath) }
        guard let built = decodeAnimation(data) else { return image(webPath) }
        cache.setObject(built, forKey: key)
        return built
    }

    static func data(name: String, ext: String) -> Data? {
        let subs: [String?] = [nil, "Data", "Resources/Data", "WebMedia"]
        for sub in subs {
            if let url = Bundle.main.url(forResource: name, withExtension: ext, subdirectory: sub) {
                return try? Data(contentsOf: url)
            }
        }
        return nil
    }

    private static func decodeAnimation(_ data: Data) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let count = CGImageSourceGetCount(source)
        guard count > 1 else {
            guard let cg = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
            return UIImage(cgImage: cg)
        }
        var frames: [UIImage] = []
        var duration: Double = 0
        for index in 0..<count {
            guard let cg = CGImageSourceCreateImageAtIndex(source, index, nil) else { continue }
            frames.append(UIImage(cgImage: cg))
            duration += frameDelay(source, index: index)
        }
        guard !frames.isEmpty else { return nil }
        return UIImage.animatedImage(with: frames, duration: max(duration, 0.08 * Double(frames.count)))
    }

    private static func frameDelay(_ source: CGImageSource, index: Int) -> Double {
        guard let props = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any] else {
            return 0.08
        }
        let dictionaries = [kCGImagePropertyGIFDictionary, kCGImagePropertyWebPDictionary]
        for key in dictionaries {
            guard let dict = props[key] as? [CFString: Any] else { continue }
            if let delay = dict[kCGImagePropertyGIFUnclampedDelayTime] as? Double, delay > 0 { return delay }
            if let delay = dict[kCGImagePropertyGIFDelayTime] as? Double, delay > 0 { return delay }
            if let delay = dict[kCGImagePropertyWebPUnclampedDelayTime] as? Double, delay > 0 { return delay }
            if let delay = dict[kCGImagePropertyWebPDelayTime] as? Double, delay > 0 { return delay }
        }
        return 0.08
    }

    static func remoteImage(_ url: URL) async -> UIImage? {
        let key = url.absoluteString as NSString
        if let cached = remoteCache.object(forKey: key) { return cached }
        let file = remoteFile(url)
        if let data = try? Data(contentsOf: file), let image = UIImage(data: data) {
            remoteCache.setObject(image, forKey: key)
            return image
        }
        guard let (data, response) = try? await URLSession.shared.data(from: url),
              let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              let image = UIImage(data: data) else { return nil }
        try? data.write(to: file, options: .atomic)
        remoteCache.setObject(image, forKey: key)
        return image
    }

    private static func remoteFile(_ url: URL) -> URL {
        let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("aidol-images", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let name = String(url.absoluteString.hashValue)
        return dir.appendingPathComponent(name)
    }
}

struct WebImage: View {
    var path: String?
    var contentMode: ContentMode = .fill
    @State private var remote: UIImage?

    var body: some View {
        Group {
            if let path, path.hasPrefix("http"), let remote {
                image(remote)
            } else if let path, let ui = resolved(path) {
                image(ui)
            } else {
                Theme.blush
            }
        }
        .task(id: path) { await loadRemote() }
    }

    @ViewBuilder
    private func image(_ ui: UIImage) -> some View {
        if ui.images != nil {
            AnimatedImage(image: ui)
        } else {
            Image(uiImage: ui)
                .resizable()
                .aspectRatio(contentMode: contentMode)
        }
    }

    private func resolved(_ path: String) -> UIImage? {
        let ext = (path as NSString).pathExtension.lowercased()
        if ext == "gif" || ext == "webp" { return WebAssets.animatedImage(path) }
        return WebAssets.image(path)
    }

    private func loadRemote() async {
        guard let path, path.hasPrefix("http"), let url = URL(string: path) else { return }
        remote = await WebAssets.remoteImage(url)
    }
}

struct AnimatedImage: UIViewRepresentable {
    var image: UIImage

    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView()
        view.contentMode = .scaleAspectFill
        view.clipsToBounds = true
        view.image = image
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        view.setContentHuggingPriority(.defaultLow, for: .vertical)
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        view.startAnimating()
        return view
    }

    func updateUIView(_ uiView: UIImageView, context: Context) {
        uiView.image = image
        uiView.startAnimating()
    }
}

struct LoopingVideo: UIViewRepresentable {
    var url: URL?
    var playing: Bool = true

    func makeUIView(context: Context) -> PlayerHost {
        let host = PlayerHost()
        host.configure(url: url, playing: playing)
        return host
    }

    func updateUIView(_ uiView: PlayerHost, context: Context) {
        uiView.configure(url: url, playing: playing)
    }
}

final class PlayerHost: UIView {
    override static var layerClass: AnyClass { AVPlayerLayer.self }
    private var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    private var looper: AVPlayerLooper?
    private var queue: AVQueuePlayer?
    private var current: URL?

    override init(frame: CGRect) {
        super.init(frame: frame)
        playerLayer.videoGravity = .resizeAspectFill
        backgroundColor = UIColor(hex: 0x1C1612)
        isAccessibilityElement = false
        setContentHuggingPriority(.defaultLow, for: .horizontal)
        setContentHuggingPriority(.defaultLow, for: .vertical)
        setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        setContentCompressionResistancePriority(.defaultLow, for: .vertical)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        playerLayer.frame = bounds
    }

    required init?(coder: NSCoder) { nil }

    func configure(url: URL?, playing: Bool) {
        guard let url else { return }
        if current != url {
            current = url
            let item = AVPlayerItem(url: url)
            let queue = AVQueuePlayer()
            queue.isMuted = true
            queue.actionAtItemEnd = .none
            looper = AVPlayerLooper(player: queue, templateItem: item)
            self.queue = queue
            playerLayer.player = queue
        }
        if playing {
            queue?.play()
        } else {
            queue?.pause()
        }
    }
}

enum TabGlyph {
    static func image(for tab: AppTab) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 24, height: 24))
        let image = renderer.image { _ in
            let stroke = UIColor.black
            stroke.setStroke()
            stroke.setFill()
            switch tab {
            case .home:
                let rect = UIBezierPath(roundedRect: CGRect(x: 4, y: 5, width: 16, height: 14), cornerRadius: 3)
                rect.lineWidth = 1.7
                rect.stroke()
                let smile = UIBezierPath()
                smile.move(to: CGPoint(x: 8, y: 14.5))
                smile.addCurve(to: CGPoint(x: 16, y: 14.5), controlPoint1: CGPoint(x: 10.2, y: 16.3), controlPoint2: CGPoint(x: 13.8, y: 16.3))
                smile.lineWidth = 1.7
                smile.lineCapStyle = .round
                smile.stroke()
                UIBezierPath(ovalIn: CGRect(x: 8.5, y: 10, width: 2, height: 2)).fill()
                UIBezierPath(ovalIn: CGRect(x: 13.5, y: 10, width: 2, height: 2)).fill()
            case .companion:
                let bubble = UIBezierPath()
                bubble.move(to: CGPoint(x: 5.5, y: 14.2))
                bubble.addCurve(to: CGPoint(x: 12, y: 7.8), controlPoint1: CGPoint(x: 5.5, y: 10.7), controlPoint2: CGPoint(x: 8.4, y: 7.8))
                bubble.addCurve(to: CGPoint(x: 18.5, y: 14.2), controlPoint1: CGPoint(x: 15.6, y: 7.8), controlPoint2: CGPoint(x: 18.5, y: 10.7))
                bubble.addCurve(to: CGPoint(x: 17.5, y: 17.4), controlPoint1: CGPoint(x: 18.5, y: 15.4), controlPoint2: CGPoint(x: 18.1, y: 16.5))
                bubble.addLine(to: CGPoint(x: 19, y: 20.5))
                bubble.addLine(to: CGPoint(x: 16.1, y: 19.5))
                bubble.addCurve(to: CGPoint(x: 12.7, y: 20.2), controlPoint1: CGPoint(x: 15.1, y: 20), controlPoint2: CGPoint(x: 13.9, y: 20.2))
                bubble.addCurve(to: CGPoint(x: 6.2, y: 13.7), controlPoint1: CGPoint(x: 9.1, y: 20.2), controlPoint2: CGPoint(x: 6.2, y: 17.4))
                bubble.lineWidth = 1.7
                bubble.lineJoinStyle = .round
                bubble.stroke()
                UIBezierPath(ovalIn: CGRect(x: 8.75, y: 12.25, width: 1.9, height: 1.9)).fill()
                UIBezierPath(ovalIn: CGRect(x: 13.35, y: 12.25, width: 1.9, height: 1.9)).fill()
            case .health:
                for (x, y) in [(5.0, 11.0), (10.0, 7.0), (15.0, 13.0), (19.0, 9.0)] {
                    let bar = UIBezierPath()
                    bar.move(to: CGPoint(x: x, y: 18))
                    bar.addLine(to: CGPoint(x: x, y: y))
                    bar.lineWidth = 1.7
                    bar.lineCapStyle = .round
                    bar.stroke()
                }
            case .discover:
                let circle = UIBezierPath(ovalIn: CGRect(x: 3, y: 3, width: 18, height: 18))
                circle.lineWidth = 1.7
                circle.stroke()
                let needle = UIBezierPath()
                needle.move(to: CGPoint(x: 14.8, y: 9.2))
                needle.addLine(to: CGPoint(x: 13.2, y: 14.2))
                needle.addLine(to: CGPoint(x: 8.2, y: 15.8))
                needle.addLine(to: CGPoint(x: 9.8, y: 10.8))
                needle.close()
                needle.lineWidth = 1.7
                needle.stroke()
            case .me:
                let head = UIBezierPath(ovalIn: CGRect(x: 8.8, y: 6.8, width: 6.4, height: 6.4))
                head.lineWidth = 1.7
                head.stroke()
                let body = UIBezierPath()
                body.move(to: CGPoint(x: 5, y: 19.5))
                body.addCurve(to: CGPoint(x: 12, y: 15.5), controlPoint1: CGPoint(x: 6.4, y: 16.9), controlPoint2: CGPoint(x: 8.8, y: 15.5))
                body.addCurve(to: CGPoint(x: 19, y: 19.5), controlPoint1: CGPoint(x: 15.2, y: 15.5), controlPoint2: CGPoint(x: 17.6, y: 16.9))
                body.lineWidth = 1.7
                body.lineCapStyle = .round
                body.stroke()
            }
        }
        return image.withRenderingMode(.alwaysTemplate)
    }
}
