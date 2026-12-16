import SwiftUI
import PhotosUI
import Vision
import ImageIO
import UniformTypeIdentifiers
import BeastCore
#if os(iOS)
import AVFoundation
#endif

/// 0.7 "From a photo": a photo of a paper list becomes a draft. The words are read on this device (Vision), line by
/// line from top to bottom, and turned into tasks by `ListWords.fromLines`; then `onDraft` is called once — the
/// chooser closes and the draft opens in the list page, to be changed and saved there.
/// The picture is only held while it is read; it is never stored.
struct PaperPhotoView: View {
    let onDraft: (ListDraft?) -> Void
    @State private var reading = false
    @State private var problem: String?
    @State private var sent = false
    /// Set when the page goes away (Back, Cancel, swiped away): a reading that ends later is dropped.
    @State private var life = Life()
    final class Life { var gone = false }
    #if os(iOS)
    @State private var pick: PhotosPickerItem?
    @State private var camera = false
    #else
    @State private var importing = false
    #endif
    private let paint = Paint.of(5)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("One task per line. Minutes after a task are read too: Make the bed 5")
                .font(.subheadline.weight(.semibold)).foregroundStyle(Look.text)
                .accessibilityIdentifier("photoHowTo")

            buttons.disabled(reading)

            if reading {
                HStack(spacing: 8) {
                    ProgressView()
                    Text("Reading the picture…").font(.subheadline.weight(.semibold)).foregroundStyle(Look.text)
                }
                .beastCard().accessibilityIdentifier("photoReading")
            }
            if let problem {
                Text(problem).font(.subheadline.weight(.semibold)).foregroundStyle(Look.text)
                    .beastCard().accessibilityIdentifier("photoProblem")
            }
        }
        #if os(iOS)
        .onChange(of: pick) { _, item in
            guard let item else { return }
            pick = nil
            reading = true; problem = nil
            Task {
                let data = try? await item.loadTransferable(type: Data.self)
                guard let data else { finish(nil, failed: "That photo could not be opened. Try another one."); return }
                read(await Task.detached(priority: .userInitiated) { PaperReader.image(from: data) }.value)
            }
        }
        .fullScreenCover(isPresented: $camera) {
            CameraShot { image in
                camera = false
                guard let image else { return }
                reading = true; problem = nil
                read(PaperReader.image(from: image))
            }
            .ignoresSafeArea()
        }
        #else
        .fileImporter(isPresented: $importing, allowedContentTypes: [.image]) { result in
            guard case .success(let url) = result else {
                if case .failure = result { problem = "That picture could not be opened. Try another one." }
                return
            }
            reading = true; problem = nil
            Task {
                // Read and made small off the main thread: a big picture must not freeze the window.
                let shot = await Task.detached(priority: .userInitiated) { () -> PaperReader.Shot?? in
                    let open = url.startAccessingSecurityScopedResource()
                    defer { if open { url.stopAccessingSecurityScopedResource() } }
                    guard let data = try? Data(contentsOf: url) else { return .none }
                    return .some(PaperReader.image(from: data))
                }.value
                guard let shot else { finish(nil, failed: "That picture could not be opened. Try another one."); return }
                read(shot)
            }
        }
        #endif
        .onAppear { life.gone = false }
        .onDisappear { life.gone = true }
    }

    @ViewBuilder private var buttons: some View {
        #if os(iOS)
        HStack(spacing: 8) {
            if showCamera {
                Button { takePhoto() } label: { Label("TAKE PHOTO", systemImage: "camera.fill").labelStyle(BigIconLabel()) }
                    .buttonStyle(SlabButton(paint, size: 22, height: 56))
                    .accessibilityIdentifier("photoTake")
            }
            PhotosPicker(selection: $pick, matching: .images) {
                Label("CHOOSE PHOTO", systemImage: "photo.on.rectangle").labelStyle(BigIconLabel())
            }
            .buttonStyle(SlabButton(paint, size: 22, height: 56))
            .accessibilityIdentifier("photoChoose")
        }
        #else
        Button { importing = true } label: {
            HStack(spacing: 8) {
                Label("CHOOSE PICTURE", systemImage: "photo.on.rectangle").labelStyle(BigIconLabel())
                KeyHint(key: "↩")
            }
        }
        .buttonStyle(SlabButton(paint, size: 22, height: 56))
        .keyboardShortcut(.defaultAction)
        .accessibilityIdentifier("photoChoose")
        #endif
    }

    #if os(iOS)
    /// No camera (the simulator, some iPads) → no Take photo. The picture run shows it anyway.
    private var showCamera: Bool {
        RunMode.showKey == "photo" || (!RunMode.isUITest && UIImagePickerController.isSourceTypeAvailable(.camera))
    }

    private func takePhoto() {
        problem = nil
        if RunMode.isUITest { problem = "The camera stays off in a test run."; return }
        let denied = "Beast Mode may not use the camera. Allow it in the system's Settings, under Beast Mode. Choose photo still works."
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: camera = true
        case .notDetermined:
            Task {
                if await AVCaptureDevice.requestAccess(for: .video) { camera = true } else { problem = denied }
            }
        default: problem = denied
        }
    }
    #endif

    private func read(_ shot: PaperReader.Shot?) {
        guard let shot else { finish(nil, failed: "That picture could not be opened. Try another one."); return }
        Task {
            let lines = await Task.detached(priority: .userInitiated) { PaperReader.lines(in: shot) }.value
            finish(ListWords.fromLines(lines), failed: "No words found in the picture. Try a sharper photo.")
        }
    }

    private func finish(_ draft: ListDraft?, failed: String) {
        reading = false
        guard let draft, !draft.isEmpty else { problem = failed; return }
        guard !sent, !life.gone else { return }
        sent = true
        onDraft(draft)
    }
}

/// A big symbol beside the words, at the slab button's size.
private struct BigIconLabel: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 6) {
            configuration.icon.font(.system(size: 22, weight: .black))
            configuration.title
        }
    }
}

/// Reads the lines of words in a picture, top to bottom. Runs off the main thread.
enum PaperReader {
    struct Shot: @unchecked Sendable {
        let image: CGImage
        let orientation: CGImagePropertyOrientation
    }

    /// A picture file (HEIC, JPEG, PNG …), turned upright and made no bigger than needed for reading.
    static func image(from data: Data) -> Shot? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: 3000,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return Shot(image: cg, orientation: .up)
    }

    #if os(iOS)
    static func image(from photo: UIImage) -> Shot? {
        guard let cg = photo.cgImage else { return nil }
        let o: CGImagePropertyOrientation
        switch photo.imageOrientation {
        case .up: o = .up
        case .down: o = .down
        case .left: o = .left
        case .right: o = .right
        case .upMirrored: o = .upMirrored
        case .downMirrored: o = .downMirrored
        case .leftMirrored: o = .leftMirrored
        case .rightMirrored: o = .rightMirrored
        @unknown default: o = .up
        }
        return Shot(image: cg, orientation: o)
    }
    #endif

    static func lines(in shot: Shot) -> [String] {
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["en-US", "sv-SE"]
        request.usesLanguageCorrection = true
        let handler = VNImageRequestHandler(cgImage: shot.image, orientation: shot.orientation, options: [:])
        guard (try? handler.perform([request])) != nil, let found = request.results else { return [] }
        let pieces: [(text: String, box: CGRect)] = found.compactMap { o in
            guard let t = o.topCandidates(1).first?.string, !t.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
            return (t, o.boundingBox)
        }
        // Pieces at the same height are one line (a task and its minutes written apart): top to bottom, then left to right.
        var rows: [(mid: CGFloat, height: CGFloat, parts: [(text: String, x: CGFloat)])] = []
        for p in pieces.sorted(by: { $0.box.midY > $1.box.midY }) {
            if let i = rows.indices.last, abs(rows[i].mid - p.box.midY) < rows[i].height * 0.5 {
                rows[i].parts.append((p.text, p.box.minX))
            } else {
                rows.append((p.box.midY, p.box.height, [(p.text, p.box.minX)]))
            }
        }
        return rows.map { $0.parts.sorted { $0.x < $1.x }.map(\.text).joined(separator: " ") }
    }
}

#if os(iOS)
/// The iPhone's camera, for one photo. Hands the photo back and keeps nothing.
private struct CameraShot: UIViewControllerRepresentable {
    let done: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.sourceType = .camera
        p.cameraCaptureMode = .photo
        p.delegate = context.coordinator
        return p
    }
    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}
    func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let done: (UIImage?) -> Void
        init(done: @escaping (UIImage?) -> Void) { self.done = done }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            done(info[.originalImage] as? UIImage)
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { done(nil) }
    }
}
#endif
