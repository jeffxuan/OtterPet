import Combine
import SwiftUI
import UniformTypeIdentifiers

struct PetWindowView: View {
    @EnvironmentObject private var appModel: AppModel
    let onOpenPanel: () -> Void

    @State private var isDropHovering = false
    @State private var pulse = false

    var body: some View {
        ZStack {
            Color.clear
            VStack(spacing: 6) {
                petStage
                stateBubble
            }
            .padding(.vertical, 10)
            .padding(.horizontal, 12)
        }
        .frame(width: 220, height: 240)
        .contentShape(Rectangle())
        .onTapGesture {
            appModel.petState = .chatting
            onOpenPanel()
        }
        .onDrop(
            of: [.fileURL],
            isTargeted: $isDropHovering,
            perform: handleDrop(providers:)
        )
        .onChange(of: isDropHovering) { _, newValue in
            appModel.setDropTarget(active: newValue)
        }
        .onAppear {
            pulse = true
        }
    }

    private var petStage: some View {
        ZStack {
            if appModel.petState == .dropReady {
                DocumentBiteView(isEating: appModel.petState == .eating)
                    .offset(x: appModel.petState == .eating ? -36 : -74, y: appModel.petState == .eating ? -16 : -62)
                    .opacity(appModel.petState == .success ? 0 : 1)
                    .animation(.spring(response: 0.45, dampingFraction: 0.72), value: appModel.petState)
            }

            if let animation = animationConfig(for: appModel.petState) {
                SpriteStripView(
                    image: bundledImage(named: animation.resource),
                    frameCount: animation.frameCount,
                    frameSize: animation.frameSize,
                    framesPerSecond: animation.framesPerSecond,
                    isPaused: appModel.isDraggingPet
                )
                .id(animation.resource)
                .frame(width: 166, height: 180)
                .shadow(color: Color.black.opacity(appModel.isDraggingPet ? 0 : 0.14), radius: appModel.isDraggingPet ? 0 : 12, x: 0, y: 8)
            } else {
                otterImage
                    .resizable()
                    .scaledToFit()
                    .frame(width: 160, height: 160)
                    .scaleEffect(eatingScale)
                    .rotationEffect(.degrees(eatingRotation))
                    .shadow(color: Color.black.opacity(appModel.isDraggingPet ? 0 : 0.14), radius: appModel.isDraggingPet ? 0 : 12, x: 0, y: 8)
                    .animation(eatingAnimation, value: pulse)
                    .animation(.spring(response: 0.28, dampingFraction: 0.72), value: appModel.petState)
            }

            if appModel.petState == .thinking {
                ProgressView()
                    .controlSize(.small)
                    .offset(x: 70, y: -62)
            }

            if appModel.petState == .success {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 28, weight: .bold))
                    .foregroundStyle(.green)
                    .offset(x: 65, y: -56)
                    .transition(.scale.combined(with: .opacity))
            }

            if appModel.petState == .failed {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(.orange)
                    .offset(x: 65, y: -56)
                    .transition(.scale.combined(with: .opacity))
            }
        }
        .frame(width: 188, height: 174)
    }

    private var stateBubble: some View {
        Text(appModel.petState.message)
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(.white)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Capsule().fill(bubbleColor))
    }

    private var otterImage: Image {
        if let image = NSImage(named: "otter-noto") ?? bundledImage(named: "otter-noto") {
            return Image(nsImage: image)
        }
        return Image(systemName: "pawprint.fill")
    }

    private func bundledImage(named name: String) -> NSImage? {
        NSImage(named: name) ??
            Bundle.module.url(forResource: name, withExtension: "png").flatMap(NSImage.init(contentsOf:))
    }

    private func animationConfig(for state: PetState) -> PetAnimationConfig? {
        switch state {
        case .idle:
            PetAnimationConfig(resource: "otter-idle-strip", frameCount: 6, framesPerSecond: 5)
        case .dropReady, .waiting:
            PetAnimationConfig(resource: "otter-waiting-strip", frameCount: 6, framesPerSecond: 6)
        case .eating:
            PetAnimationConfig(resource: "otter-eating-strip", frameCount: 8, framesPerSecond: 9)
        case .thinking, .chatting:
            PetAnimationConfig(resource: "otter-thinking-strip", frameCount: 6, framesPerSecond: 7)
        case .music, .light:
            PetAnimationConfig(resource: "otter-music-strip", frameCount: 6, framesPerSecond: 7)
        case .success:
            PetAnimationConfig(resource: "otter-success-strip", frameCount: 6, framesPerSecond: 8)
        case .failed:
            PetAnimationConfig(resource: "otter-failed-strip", frameCount: 6, framesPerSecond: 4)
        }
    }

    private var bubbleColor: Color {
        switch appModel.petState {
        case .failed:
            Color.orange
        case .success:
            Color.green
        case .dropReady, .eating, .light:
            Color(red: 0.10, green: 0.48, blue: 0.43)
        default:
            Color(red: 0.17, green: 0.24, blue: 0.27)
        }
    }

    private var eatingScale: CGFloat {
        switch appModel.petState {
        case .eating:
            pulse ? 1.07 : 0.98
        case .dropReady:
            1.04
        default:
            1.0
        }
    }

    private var eatingRotation: Double {
        appModel.petState == .eating ? (pulse ? -3 : 3) : 0
    }

    private var eatingAnimation: Animation? {
        appModel.petState == .eating
            ? .easeInOut(duration: 0.22).repeatForever(autoreverses: true)
            : nil
    }

    private func handleDrop(providers: [NSItemProvider]) -> Bool {
        let fileProviders = providers.filter { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }
        guard !fileProviders.isEmpty else { return false }

        let collector = DropURLCollector()
        let group = DispatchGroup()

        for provider in fileProviders {
            group.enter()
            provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                defer { group.leave() }
                if let data = item as? Data,
                   let url = URL(dataRepresentation: data, relativeTo: nil) {
                    collector.append(url)
                } else if let url = item as? URL {
                    collector.append(url)
                }
            }
        }

        group.notify(queue: .main) {
            let urls = collector.urls
            if !urls.isEmpty {
                onOpenPanel()
                appModel.importDocuments(urls)
            }
        }
        return true
    }
}

private struct PetAnimationConfig {
    let resource: String
    let frameCount: Int
    let framesPerSecond: Double
    let frameSize = CGSize(width: 192, height: 208)
}

private final class DropURLCollector: @unchecked Sendable {
    private let lock = NSLock()
    private var storage: [URL] = []

    var urls: [URL] {
        lock.lock()
        defer { lock.unlock() }
        return storage
    }

    func append(_ url: URL) {
        lock.lock()
        storage.append(url)
        lock.unlock()
    }
}

private struct SpriteStripView: View {
    let image: NSImage?
    let frameCount: Int
    let frameSize: CGSize
    let framesPerSecond: Double
    let isPaused: Bool

    @State private var frame = 0
    @State private var cachedFrames: [NSImage] = []

    private var timer: Publishers.Autoconnect<Timer.TimerPublisher> {
        Timer.publish(every: 1 / framesPerSecond, on: .main, in: .common).autoconnect()
    }

    var body: some View {
        GeometryReader { geometry in
            if !cachedFrames.isEmpty {
                Image(nsImage: cachedFrames[min(frame, cachedFrames.count - 1)])
                    .resizable()
                    .interpolation(.high)
                    .frame(width: geometry.size.width, height: geometry.size.height)
            } else {
                Image(systemName: "pawprint.fill")
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(.secondary)
            }
        }
        .aspectRatio(frameSize.width / frameSize.height, contentMode: .fit)
        .onAppear {
            cachedFrames = Self.sliceFrames(image: image, frameCount: frameCount, frameSize: frameSize)
        }
        .onChange(of: image) { _, newImage in
            frame = 0
            cachedFrames = Self.sliceFrames(image: newImage, frameCount: frameCount, frameSize: frameSize)
        }
        .onReceive(timer) { _ in
            guard !isPaused else { return }
            frame = (frame + 1) % frameCount
        }
    }

    private static func sliceFrames(image: NSImage?, frameCount: Int, frameSize: CGSize) -> [NSImage] {
        guard let image,
              let source = image.cgImage(forProposedRect: nil, context: nil, hints: nil),
              frameCount > 0 else {
            return []
        }

        let sourceWidth = source.width
        let sourceHeight = source.height
        let frameWidth = sourceWidth / frameCount
        guard frameWidth > 0, sourceHeight > 0 else { return [] }

        return (0..<frameCount).compactMap { index in
            let rect = CGRect(x: index * frameWidth, y: 0, width: frameWidth, height: sourceHeight)
            guard let cropped = source.cropping(to: rect) else { return nil }
            let size = NSSize(width: frameSize.width, height: frameSize.height)
            return NSImage(cgImage: cropped, size: size)
        }
    }
}

private struct DocumentBiteView: View {
    let isEating: Bool

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8)
                .fill(Color.white)
                .frame(width: 46, height: 58)
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color(red: 0.75, green: 0.82, blue: 0.84), lineWidth: 2)
                )
                .overlay(alignment: .topTrailing) {
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: 0))
                        path.addLine(to: CGPoint(x: 13, y: 0))
                        path.addLine(to: CGPoint(x: 13, y: 13))
                        path.closeSubpath()
                    }
                    .fill(Color(red: 0.88, green: 0.93, blue: 0.94))
                    .frame(width: 13, height: 13)
                    .padding(6)
                }

            VStack(spacing: 5) {
                Capsule().fill(Color(red: 0.55, green: 0.67, blue: 0.70)).frame(width: 24, height: 3)
                Capsule().fill(Color(red: 0.69, green: 0.78, blue: 0.80)).frame(width: 30, height: 3)
                Capsule().fill(Color(red: 0.69, green: 0.78, blue: 0.80)).frame(width: 18, height: 3)
            }
            .offset(y: 5)

            if isEating {
                Circle()
                    .fill(Color(red: 0.78, green: 0.56, blue: 0.45))
                    .frame(width: 15, height: 15)
                    .offset(x: 18, y: -22)
            }
        }
        .rotationEffect(.degrees(isEating ? -16 : -7))
        .scaleEffect(isEating ? 0.78 : 1)
    }
}
