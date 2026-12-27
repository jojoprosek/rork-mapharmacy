import SwiftUI
import PhotosUI
import AVFoundation
import UIKit

/// Photo d'ordonnance : appareil photo ou galerie, réduite avant envoi.
struct PhotoInput: View {
    @Binding var data: Data?
    @State private var item: PhotosPickerItem?
    @State private var showCamera = false

    var body: some View {
        VStack(spacing: 12) {
            if let data, let image = UIImage(data: data) {
                Image(uiImage: image).resizable().scaledToFit().frame(maxHeight: 200)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            HStack(spacing: 10) {
                Button { showCamera = true } label: { Label("Photo", systemImage: "camera.fill") }.buttonStyle(.soft)
                PhotosPicker(selection: $item, matching: .images) { Label("Galerie", systemImage: "photo.fill") }.buttonStyle(.soft)
            }
        }
        .onChange(of: item) { _, item in
            Task {
                if let raw = try? await item?.loadTransferable(type: Data.self) { data = Self.compress(raw) }
            }
        }
        .fullScreenCover(isPresented: $showCamera) {
            CameraView { raw in data = Self.compress(raw) }
        }
    }

    static func compress(_ raw: Data) -> Data? {
        guard let image = UIImage(data: raw) else { return nil }
        let scale = min(1, 1600 / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.7) { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

struct CameraView: View {
    let onPhoto: (Data) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var camera = CameraController()

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            switch camera.state {
            case .ready:
                CameraPreview(session: camera.session).ignoresSafeArea()
            case .denied:
                VStack(spacing: 14) {
                    Text("L'accès à l'appareil photo est refusé.")
                    Button("Ouvrir les Réglages") {
                        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                    }
                    .buttonStyle(.green)
                }
                .padding(30)
            case .unavailable:
                Text("Aucun appareil photo disponible. Utilisez la galerie.").padding(30).multilineTextAlignment(.center)
            case .loading:
                ProgressView()
            }
            VStack {
                HStack {
                    Button("Annuler") { dismiss() }.font(.headline).padding()
                    Spacer()
                }
                Spacer()
                if camera.state == .ready {
                    Button {
                        camera.capture { data in
                            onPhoto(data)
                            dismiss()
                        }
                    } label: {
                        Circle().fill(.white).frame(width: 70, height: 70).padding(6).overlay(Circle().stroke(.white, lineWidth: 3))
                    }
                    .accessibilityLabel("Prendre la photo")
                    .padding(.bottom, 20)
                }
            }
        }
        .foregroundStyle(.white)
        .task { await camera.start() }
        .onDisappear { camera.stop() }
    }
}

@Observable
final class CameraController: NSObject, AVCapturePhotoCaptureDelegate {
    enum State { case loading, ready, denied, unavailable }

    var state = State.loading
    @ObservationIgnored let session = AVCaptureSession()
    @ObservationIgnored private let output = AVCapturePhotoOutput()
    @ObservationIgnored private var completion: ((Data) -> Void)?

    func start() async {
        guard await AVCaptureDevice.requestAccess(for: .video) else { state = .denied; return }
        let devices = AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera, .external],
                                                       mediaType: .video, position: .unspecified).devices
        guard let device = devices.first(where: { $0.position == .back }) ?? devices.first,
              let input = try? AVCaptureDeviceInput(device: device),
              session.canAddInput(input), session.canAddOutput(output) else { state = .unavailable; return }
        session.beginConfiguration()
        session.sessionPreset = .photo
        session.addInput(input)
        session.addOutput(output)
        session.commitConfiguration()
        let session = session
        await Task.detached { session.startRunning() }.value
        state = .ready
    }

    func stop() {
        let session = session
        Task.detached { session.stopRunning() }
    }

    func capture(_ completion: @escaping (Data) -> Void) {
        self.completion = completion
        output.capturePhoto(with: AVCapturePhotoSettings(), delegate: self)
    }

    nonisolated func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard let data = photo.fileDataRepresentation() else { return }
        Task { @MainActor in
            completion?(data)
            completion = nil
        }
    }
}

struct CameraPreview: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    }

    func makeUIView(context: Context) -> PreviewView {
        let view = PreviewView()
        if let layer = view.layer as? AVCaptureVideoPreviewLayer {
            layer.session = session
            layer.videoGravity = .resizeAspectFill
        }
        return view
    }

    func updateUIView(_ uiView: PreviewView, context: Context) {}
}
