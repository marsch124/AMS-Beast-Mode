import SwiftUI
import BeastCore
import ImageIO
import UniformTypeIdentifiers
#if os(iOS)
import PhotosUI
import AVFoundation
#endif

// 0.7: a proof photo at the end of a Beast Mode. The owner's private picture: it stays in the app's own folder
// (`<home>/Photos/<run id>.jpg`, synced by iCloud like the lists), is never logged, never in the safety copies.
// Pictures and tests: "-summary -show:proof" and "-open:log -show:proof" show an invented picture drawn in code.

/// A decoded picture that can cross from the background to the screen.
struct ProofPicture: @unchecked Sendable {
    let image: CGImage

    /// "-show:proof": an invented picture stands in for a real one.
    @MainActor static var invented: Bool { RunMode.showKey == "proof" }

    /// Made small: at most 1600 px on its long side, JPEG at 0.7, upright, with no camera details (place, time) in it.
    nonisolated static func prepare(_ raw: Data) -> Data? {
        guard let src = CGImageSourceCreateWithData(raw as CFData, nil) else { return nil }
        let opts: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
                                     kCGImageSourceThumbnailMaxPixelSize: 1600, kCGImageSourceShouldCacheImmediately: true]
        guard let img = CGImageSourceCreateThumbnailAtIndex(src, 0, opts as CFDictionary) else { return nil }
        let out = NSMutableData()
        guard let dest = CGImageDestinationCreateWithData(out, UTType.jpeg.identifier as CFString, 1, nil) else { return nil }
        CGImageDestinationAddImage(dest, img, [kCGImageDestinationLossyCompressionQuality: 0.7] as CFDictionary)
        guard CGImageDestinationFinalize(dest) else { return nil }
        return out as Data
    }

    /// iCloud is fetching the file right now (its stand-in exists and a download is under way).
    nonisolated static func isDownloading(_ url: URL) -> Bool {
        let keys: Set<URLResourceKey> = [.ubiquitousItemIsDownloadingKey, .ubiquitousItemDownloadingStatusKey]
        guard let v = try? url.resourceValues(forKeys: keys) else { return false }
        if v.ubiquitousItemIsDownloading == true { return true }
        // Known to iCloud and fetched (but an older version): it is coming.
        return v.ubiquitousItemDownloadingStatus == .downloaded
    }

    /// What a look at the file finds.
    enum Found: Sendable { case picture(ProofPicture), waiting, missing, unreadable }

    /// Never waits for iCloud: a file that is not here yet is asked for, and "waiting" comes back.
    nonisolated static func look(at url: URL, inCloud: Bool) -> Found {
        let fm = FileManager.default
        let standIn = url.deletingLastPathComponent().appendingPathComponent("." + url.lastPathComponent + ".icloud")
        if !Store.photoIsHere(url) {
            if inCloud || fm.fileExists(atPath: standIn.path) {
                try? fm.startDownloadingUbiquitousItem(at: url)
                return .waiting
            }
            return .missing
        }
        guard let bytes = Store.readPhoto(at: url), let src = CGImageSourceCreateWithData(bytes as CFData, nil),
              let img = CGImageSourceCreateImageAtIndex(src, 0, [kCGImageSourceShouldCacheImmediately: true] as CFDictionary) else { return .unreadable }
        return .picture(ProofPicture(image: img))
    }
}

/// Clears the photo files of removed Beast Modes once, as soon as the store has read its file.
@MainActor
enum ProofPhotoTidy {
    private static var done = false
    static func runOnceWhenLoaded() async {
        // 0.7 review: photos kept while iCloud was off join the iCloud Photos folder.
        for _ in 0..<150 where !done {
            // The move waits for the shared file too (it decides which photos belong to this data).
            if let store = AppHandles.store, store.tidyPhotos() { store.movePhotosIntoCloud(); done = true; return }
            try? await Task.sleep(nanoseconds: 2_000_000_000)
        }
    }
}

// MARK: - The invented picture (pictures and tests only)

/// A made bed, drawn in plain shapes, with "PROOF PHOTO" on it. Never a real photo.
struct InventedProof: View {
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack(alignment: .topLeading) {
                LinearGradient(colors: [Color(hex: 0xA9C4E0), Color(hex: 0xDDE7F1)], startPoint: .top, endPoint: .bottom)
                Rectangle().fill(Color(hex: 0xB88A5E)).frame(height: h * 0.3).offset(y: h * 0.7)
                // Head board, the bed, the pillows, the blanket folded back.
                RoundedRectangle(cornerRadius: 6).fill(Color(hex: 0x6E4A2E)).frame(width: w * 0.62, height: h * 0.34).offset(x: w * 0.19, y: h * 0.22)
                RoundedRectangle(cornerRadius: 8).fill(Color(hex: 0xF4F1EA)).frame(width: w * 0.7, height: h * 0.32).offset(x: w * 0.15, y: h * 0.46)
                Capsule().fill(.white).frame(width: w * 0.2, height: h * 0.1).offset(x: w * 0.24, y: h * 0.42)
                Capsule().fill(.white).frame(width: w * 0.2, height: h * 0.1).offset(x: w * 0.56, y: h * 0.42)
                RoundedRectangle(cornerRadius: 6).fill(Color(hex: 0x34507E)).frame(width: w * 0.7, height: h * 0.22).offset(x: w * 0.15, y: h * 0.58)
                Rectangle().fill(Color(hex: 0xF6C23A)).frame(width: w * 0.7, height: h * 0.03).offset(x: w * 0.15, y: h * 0.58)
                Text("PROOF PHOTO").font(Look.heavy(18)).foregroundStyle(Color(hex: 0x1A120C).opacity(0.7))
                    .padding(8)
            }
        }
        .accessibilityLabel("Proof photo")
    }
}

// MARK: - Showing it

/// The photo of a finished Beast Mode, rounded, as wide as the facts, at most 260 pt tall; a tap shows it big.
struct ProofPhotoBlock: View {
    @EnvironmentObject private var store: Store
    let record: RunRecord
    var invented = false
    @State private var found: ProofPicture.Found?
    @State private var big = false

    private var key: String { "\(record.photo ?? "")|\(record.changedAt.timeIntervalSinceReferenceDate)" }

    var body: some View {
        Group {
            if invented {
                tappable { InventedProof() }
            } else {
                switch found {
                case .picture(let p)?: tappable { Image(decorative: p.image, scale: 1).resizable().scaledToFill() }
                case .waiting?: note("icloud.and.arrow.down", "The photo is on its way from iCloud.")
                case .missing?: note("photo", "The photo is not on this device.")
                case .unreadable?: note("photo", "The photo could not be shown.")
                case nil: note("photo", "Getting the photo …")
                }
            }
        }
        .task(id: key) { await look() }
        .bigPhoto(isPresented: $big) {
            ProofBig(picture: { if case .picture(let p)? = found { return p } else { return nil } }(), invented: invented)
        }
    }

    /// Looks for the file; while iCloud is still bringing it, looks again every 3 seconds (only while this is open).
    /// In iCloud a file that has not started arriving after about 60 seconds counts as not on this device.
    private func look() async {
        guard !invented, let url = store.photoURL(for: record) else { found = .missing; return }
        let cloud = store.inCloud
        let began = Date()
        while !Task.isCancelled {
            let f = await Task.detached(priority: .userInitiated) { ProofPicture.look(at: url, inCloud: cloud) }.value
            guard case .waiting = f else { found = f; return }
            if Date().timeIntervalSince(began) > 60,
               await Task.detached(priority: .utility, operation: { !ProofPicture.isDownloading(url) }).value {
                // Re-review: keep looking, slowly — it may still arrive (the other device uploading, internet back).
                found = .missing
                try? await Task.sleep(nanoseconds: 15_000_000_000)
                continue
            }
            found = f
            try? await Task.sleep(nanoseconds: 3_000_000_000)
        }
    }

    private func tappable<C: View>(@ViewBuilder _ content: () -> C) -> some View {
        Button { big = true } label: {
            Color.clear.frame(maxWidth: .infinity).frame(height: 260)
                .overlay { content() }
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Proof photo. Shows it big.")
        .accessibilityIdentifier("proofPhoto")
    }

    private func note(_ symbol: String, _ words: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol).font(.system(size: 22, weight: .bold)).foregroundStyle(Look.blue)
            Text(words).font(.subheadline.weight(.semibold)).foregroundStyle(Look.soft)
        }
        .beastCard(Look.field)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("proofPhotoNote")
    }
}

/// The photo big, on the whole screen, with Done (Esc on the Mac).
struct ProofBig: View {
    let picture: ProofPicture?
    var invented = false
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Spacer()
                Button("Done") { dismiss() }.buttonStyle(.plain).font(.body.weight(.heavy)).foregroundStyle(Look.rust)
                    .keyboardShortcut(.cancelAction).accessibilityIdentifier("proofBigDone")
            }
            Spacer(minLength: 0)
            if invented {
                InventedProof().aspectRatio(3 / 4, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 8))
            } else if let picture {
                Image(decorative: picture.image, scale: 1).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 8))
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(Look.page.ignoresSafeArea())
        #if os(macOS)
        .frame(minWidth: 560, idealWidth: 760, minHeight: 520, idealHeight: 700)
        #endif
    }
}

private extension View {
    @ViewBuilder func bigPhoto<C: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> C) -> some View {
        #if os(iOS)
        fullScreenCover(isPresented: isPresented, content: content)
        #else
        sheet(isPresented: isPresented, content: content)
        #endif
    }
}

// MARK: - Taking it (the summary)

/// On the summary, between the facts and DONE: "ADD PROOF PHOTO" — or the photo with Retake and Remove photo.
struct ProofPhotoSection: View {
    @EnvironmentObject private var store: Store
    let record: RunRecord
    @State private var camera = false
    @State private var library = false
    @State private var importing = false
    @State private var noCamera = false
    @State private var busy = false
    #if os(iOS)
    @State private var picked: PhotosPickerItem?
    #endif

    private var invented: Bool { ProofPicture.invented }
    private var hasPhoto: Bool { record.photo != nil || invented }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if hasPhoto {
                ProofPhotoBlock(record: record, invented: invented)
                HStack(spacing: 6) {
                    Button { take() } label: { Label(RunMode.isMac ? "Other picture" : "Retake", systemImage: RunMode.isMac ? "photo.fill" : "camera.fill") }
                        .buttonStyle(SlabButton(Paint.of(5), size: 15, height: 32)).accessibilityIdentifier("proofRetake")
                    Button { remove() } label: { Label(RunMode.isMac ? "Remove picture" : "Remove photo", systemImage: "trash.fill") }
                        .buttonStyle(SlabButton(Paint.of(4), size: 15, height: 32)).accessibilityIdentifier("proofRemove")
                }.disabled(busy)
            } else {
                Button { take() } label: {
                    HStack(spacing: 8) { Image(systemName: RunMode.isMac ? "photo.fill" : "camera.fill"); Text(RunMode.isMac ? "ADD PROOF PICTURE" : "ADD PROOF PHOTO") }
                }
                .buttonStyle(SlabButton(Paint.of(5), size: 20, height: 38)).disabled(busy).accessibilityIdentifier("proofAdd")
            }
            if noCamera {
                Text("Beast Mode may not use the camera. Allow it in the system's Settings — or pick a photo.")
                    .font(.footnote.weight(.semibold)).foregroundStyle(Look.soft).accessibilityIdentifier("proofNoCamera")
            }
        }
        #if os(iOS)
        .fullScreenCover(isPresented: $camera) {
            CameraPicker { image in
                camera = false
                guard let image else { return }
                busy = true
                Task {   // the camera's big picture is turned into bytes off the main thread
                    let raw = await Task.detached(priority: .userInitiated) { image.jpegData(compressionQuality: 0.95) }.value
                    if let raw { keep(raw) } else { busy = false; store.say("The photo could not be kept.") }
                }
            }.ignoresSafeArea()
        }
        .photosPicker(isPresented: $library, selection: $picked, matching: .images)
        .onChange(of: picked) { _, item in
            guard let item else { return }
            picked = nil
            Task {
                if let raw = try? await item.loadTransferable(type: Data.self) { keep(raw) } else { store.say("The photo could not be kept.") }
            }
        }
        #else
        .fileImporter(isPresented: $importing, allowedContentTypes: [.image]) { result in
            guard case .success(let url) = result else { return }
            Task {
                let raw = await Task.detached(priority: .userInitiated) { () -> Data? in
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    return try? Data(contentsOf: url)
                }.value
                if let raw { keep(raw) } else { store.say("The picture could not be read.") }
            }
        }
        #endif
    }

    private func take() {
        #if os(macOS)
        importing = true
        #else
        // Test and picture runs never ask for the camera.
        guard !Prefs.quiet, UIImagePickerController.isSourceTypeAvailable(.camera) else { noCamera = true; library = true; return }
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: noCamera = false; camera = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { ok in
                Task { @MainActor in if ok { noCamera = false; camera = true } else { noCamera = true; library = true } }
            }
        default: noCamera = true; library = true
        }
        #endif
    }

    /// Made small off the main thread, then kept by the store.
    private func keep(_ raw: Data) {
        busy = true
        let id = record.id
        Task {
            let small = await Task.detached(priority: .userInitiated) { ProofPicture.prepare(raw) }.value
            if let small { await store.setPhoto(small, for: id) } else { store.say("The photo could not be kept.") }
            busy = false
        }
    }

    private func remove() {
        let id = record.id
        let store = store
        busy = true
        Task {
            let r = await store.removePhoto(for: id)
            busy = false
            guard r.removed else { return }
            if let bytes = r.bytes {
                store.say("Photo removed.") { Task { await store.setPhoto(bytes, for: id) } }
            } else {
                store.say("Photo removed.")
            }
        }
    }
}

#if os(iOS)
/// The system camera, for one photo.
private struct CameraPicker: UIViewControllerRepresentable {
    let done: (UIImage?) -> Void

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.sourceType = .camera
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
