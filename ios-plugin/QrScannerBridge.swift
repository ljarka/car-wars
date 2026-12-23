// Native iOS QR scanner bridge (AVFoundation, no third-party deps). Compiled into the exported
// Xcode project as `dummy.swift` by `scripts/export-ios.sh` and started from
// `godot_apple_embedded_plugins_initialize()`. Watches `Documents/.qr_scan.req` (Godot `user://`)
// and writes the JSON result atomically to `Documents/.qr_scan.res`.
import AVFoundation
import Foundation
import UIKit

@_cdecl("carwars_ios_qr_init")
public func carwars_ios_qr_init() {
    DispatchQueue.main.async {
        CarWarsQrBridge.shared.start()
    }
}

@_cdecl("carwars_ios_qr_deinit")
public func carwars_ios_qr_deinit() {
    DispatchQueue.main.async {
        CarWarsQrBridge.shared.stop()
    }
}

private final class CarWarsQrBridge {
    static let shared = CarWarsQrBridge()

    private var dirFd: Int32 = -1
    private var source: DispatchSourceFileSystemObject?
    private var activeObserver: NSObjectProtocol?
    private var scanning = false

    private var docsUrl: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    private var reqUrl: URL { docsUrl.appendingPathComponent(".qr_scan.req") }
    private var resUrl: URL { docsUrl.appendingPathComponent(".qr_scan.res") }

    func start() {
        guard source == nil else { return }
        let path = docsUrl.path
        dirFd = open(path, O_EVTONLY)
        if dirFd >= 0 {
            let src = DispatchSource.makeFileSystemObjectSource(
                fileDescriptor: dirFd, eventMask: .write, queue: .main
            )
            src.setEventHandler { [weak self] in self?.checkRequest() }
            src.setCancelHandler { [weak self] in
                if let fd = self?.dirFd, fd >= 0 { close(fd) }
                self?.dirFd = -1
            }
            source = src
            src.resume()
        }
        activeObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in self?.checkRequest() }
        checkRequest()
    }

    func stop() {
        source?.cancel()
        source = nil
        if let obs = activeObserver { NotificationCenter.default.removeObserver(obs) }
        activeObserver = nil
        scanning = false
    }

    private func checkRequest() {
        guard !scanning, FileManager.default.fileExists(atPath: reqUrl.path) else { return }
        try? FileManager.default.removeItem(at: reqUrl)
        try? FileManager.default.removeItem(at: resUrl)
        scanning = true
        beginScan()
    }

    private func beginScan() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            presentScanner()
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    if granted {
                        self?.presentScanner()
                    } else {
                        self?.finish(status: "denied", text: nil)
                    }
                }
            }
        default:
            finish(status: "denied", text: nil)
        }
    }

    private func presentScanner() {
        guard let top = topViewController() else {
            finish(status: "unavailable", text: nil)
            return
        }
        let vc = QrScannerViewController { [weak self] status, text in
            self?.finish(status: status, text: text)
        }
        vc.modalPresentationStyle = .overFullScreen
        top.present(vc, animated: true)
    }

    private func finish(status: String, text: String?) {
        scanning = false
        var payload: [String: String] = ["status": status]
        if let t = text { payload["text"] = t }
        guard let data = try? JSONSerialization.data(withJSONObject: payload) else { return }
        let tmp = docsUrl.appendingPathComponent(".qr_scan.res.tmp")
        try? data.write(to: tmp, options: .atomic)
        try? FileManager.default.removeItem(at: resUrl)
        try? FileManager.default.moveItem(at: tmp, to: resUrl)
    }

    private func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let window = scenes.flatMap { $0.windows }.first(where: { $0.isKeyWindow })
            ?? scenes.flatMap { $0.windows }.first
        var vc = window?.rootViewController
        while let next = vc?.presentedViewController { vc = next }
        return vc
    }
}

private final class QrScannerViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    private let completion: (String, String?) -> Void
    private let session = AVCaptureSession()
    private let sessionQueue = DispatchQueue(label: "io.carwars.qr.session")
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var rotationCoordinator: AnyObject?
    private var delivered = false
    private let reticle = QrReticleView()
    private let closeBtn = UIButton(type: .system)

    init(completion: @escaping (String, String?) -> Void) {
        self.completion = completion
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
    override var prefersStatusBarHidden: Bool { true }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupCamera()
        reticle.backgroundColor = .clear
        reticle.isUserInteractionEnabled = false
        view.addSubview(reticle)

        closeBtn.setTitle("✕", for: .normal)
        closeBtn.titleLabel?.font = .systemFont(ofSize: 22, weight: .bold)
        closeBtn.setTitleColor(.white, for: .normal)
        closeBtn.backgroundColor = UIColor(red: 0.11, green: 0.08, blue: 0.07, alpha: 0.78)
        closeBtn.layer.cornerRadius = 10
        closeBtn.addTarget(self, action: #selector(onClose), for: .touchUpInside)
        view.addSubview(closeBtn)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
        reticle.frame = view.bounds
        let safe = view.safeAreaInsets
        closeBtn.frame = CGRect(x: view.bounds.width - safe.right - 68, y: safe.top + 16, width: 52, height: 48)
        updatePreviewRotation()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        stopSession()
    }

    private func setupCamera() {
        let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
            ?? AVCaptureDevice.default(for: .video)
        guard let cam = device, let input = try? AVCaptureDeviceInput(device: cam) else {
            deliver(status: "unavailable", text: nil)
            return
        }
        let output = AVCaptureMetadataOutput()
        guard session.canAddInput(input), session.canAddOutput(output) else {
            deliver(status: "unavailable", text: nil)
            return
        }
        session.addInput(input)
        session.addOutput(output)
        output.setMetadataObjectsDelegate(self, queue: .main)
        if output.availableMetadataObjectTypes.contains(.qr) {
            output.metadataObjectTypes = [.qr]
        } else {
            deliver(status: "unavailable", text: nil)
            return
        }
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.insertSublayer(layer, at: 0)
        previewLayer = layer
        if #available(iOS 17.0, *) {
            rotationCoordinator = AVCaptureDevice.RotationCoordinator(device: cam, previewLayer: layer)
        }
        updatePreviewRotation()
        sessionQueue.async { [weak self] in self?.session.startRunning() }
    }

    private func updatePreviewRotation() {
        guard let conn = previewLayer?.connection else { return }
        if #available(iOS 17.0, *), let coord = rotationCoordinator as? AVCaptureDevice.RotationCoordinator {
            let angle = coord.videoRotationAngleForHorizonLevelPreview
            if conn.isVideoRotationAngleSupported(angle) { conn.videoRotationAngle = angle }
            return
        }
        if conn.isVideoOrientationSupported,
           let orient = view.window?.windowScene?.interfaceOrientation {
            switch orient {
            case .landscapeLeft: conn.videoOrientation = .landscapeLeft
            case .landscapeRight: conn.videoOrientation = .landscapeRight
            case .portraitUpsideDown: conn.videoOrientation = .portraitUpsideDown
            default: conn.videoOrientation = .portrait
            }
        }
    }

    func metadataOutput(
        _ output: AVCaptureMetadataOutput,
        didOutput metadataObjects: [AVMetadataObject],
        from connection: AVCaptureConnection
    ) {
        guard !delivered else { return }
        for obj in metadataObjects {
            if let qr = obj as? AVMetadataMachineReadableCodeObject,
               let value = qr.stringValue, !value.isEmpty {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
                deliver(status: "ok", text: value)
                return
            }
        }
    }

    @objc private func onClose() {
        deliver(status: "cancelled", text: nil)
    }

    private func deliver(status: String, text: String?) {
        guard !delivered else { return }
        delivered = true
        stopSession()
        dismiss(animated: true) { [completion] in completion(status, text) }
    }

    private func stopSession() {
        let cap = session
        sessionQueue.async {
            if cap.isRunning { cap.stopRunning() }
        }
    }
}

private final class QrReticleView: UIView {
    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext() else { return }
        let side = min(rect.width, rect.height) * 0.62
        let box = CGRect(x: (rect.width - side) / 2, y: (rect.height - side) / 2, width: side, height: side)
        ctx.setFillColor(UIColor(white: 0, alpha: 0.52).cgColor)
        ctx.fill(rect)
        ctx.setBlendMode(.clear)
        ctx.addPath(UIBezierPath(roundedRect: box, cornerRadius: 14).cgPath)
        ctx.fillPath()
        ctx.setBlendMode(.normal)
        ctx.setStrokeColor(UIColor(red: 1.0, green: 0.84, blue: 0.34, alpha: 1.0).cgColor)
        ctx.setLineWidth(4)
        ctx.addPath(UIBezierPath(roundedRect: box, cornerRadius: 14).cgPath)
        ctx.strokePath()
    }
}
