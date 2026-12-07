import UIKit
import AVFoundation
import CoreData

class CameraViewController: UIViewController, AVCaptureVideoDataOutputSampleBufferDelegate{
   
    @IBOutlet weak var cameraView: UIView!
    @IBOutlet weak var faceView: FaceView!
    @IBOutlet weak var resultView: UIView!
    
    
    private let enrolledImage = UIImageView()
    private let identifiedImage = UIImageView()
    private let profileLabel = UILabel()
    private let similarityLabel = UILabel()
    private let livenessValue = UILabel()
    private let thresholdValue = UILabel()
    private let yawValue = UILabel()
    private let rollValue = UILabel()
    private let pitchValue = UILabel()
    private let resultScroll = UIScrollView()

    var onEnrollmentCapture: ((Data, Data) -> Void)?
    private var isEnrollment: Bool { onEnrollmentCapture != nil }
    private let matchDetailsButton = TruverionButton(type: .system)
    private let registerButton = TruverionButton(type: .system)
    private struct PreparedEnrollment {
        let template: Data
        let portrait: Data
        let generation: Int
        let time: TimeInterval
    }
    private var enrollmentFrame: PreparedEnrollment?
    private var readyEnrollment: PreparedEnrollment?
    private let matchedNameLabel = UILabel()
    private var enrollmentRequested = false

    private let scoreLabel = UILabel()
    private let sessionQueue = DispatchQueue(label: "tech.truverion.face.camera.session", qos: .userInitiated)
    private let cameraStateLock = NSLock()
    private var cameraGeneration = 0
    private var activePosition: AVCaptureDevice.Position?
    private var analyzedGeneration: Int?
    private var cameraClosed = false
    private let captureQueue = DispatchQueue(label: "tech.truverion.face.capture")
    private let frameContext = CIContext()
    private lazy var matchContext = persistentContainer.newBackgroundContext()
    var session = AVCaptureSession()
    var recognitionEnabled = true
    private var displayedProfile: NSManagedObjectID?
    private var pendingMatch: (profile: NSManagedObjectID, start: Double, lastFrame: Double)?
    private let cameraSwitch = TruverionButton(type: .system)
    private var canSwitchCamera = false

    var livenessThreshold = Float(0)
    var matchingThreshold = Float(0)

    lazy var persistentContainer: NSPersistentContainer = {
        let container = NSPersistentContainer(name: ViewController.CORE_DATA_NAME)
        container.loadPersistentStores(completionHandler: { (storeDescription, error) in
            if let error = error as NSError? {
                fatalError("Unresolved error \(error), \(error.userInfo)")
            }
        })
        return container
    }()
    
    override func viewDidLoad() {
        super.viewDidLoad()
        // Do any additional setup after loading the view.
        
        cameraView.translatesAutoresizingMaskIntoConstraints = true
        cameraView.frame = view.bounds
        
        faceView.translatesAutoresizingMaskIntoConstraints = true
        faceView.frame = view.bounds

        cameraView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        faceView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        configureCameraControls()
        if !isEnrollment { configureResult() }

        let defaults = UserDefaults.standard
        livenessThreshold = defaults.float(forKey: "liveness_threshold")
        matchingThreshold = defaults.float(forKey: "matching_threshold")

        
        AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
            DispatchQueue.main.async {
                guard let self = self, !self.cameraClosed else { return }
                if granted {
                    self.sessionQueue.async {
                        let front = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
                        self.startCamera(cameraLens: front == nil ? .back : .front)
                    }
                } else {
                    self.scoreLabel.text = "  Allow camera access in Settings  "
                }
            }
        }
    }
    
    override var preferredStatusBarStyle: UIStatusBarStyle {
        resultView?.isHidden == false ? .darkContent : .lightContent
    }

    private func configureCameraControls() {
        let close = TruverionButton(type: .system)
        close.setImage(UIImage(systemName: "xmark"), for: .normal)
        close.accessibilityLabel = "Close camera"
        close.tintColor = .white
        close.installGlass(radius: 22)
        close.addTarget(self, action: #selector(closeCamera), for: .touchUpInside)

        let title = UILabel()
        title.text = isEnrollment ? "Register a face" : "Liveness + Recognition"
        title.textColor = .white
        title.textAlignment = .center
        title.font = UIFontMetrics(forTextStyle: .title2).scaledFont(for: .systemFont(ofSize: isEnrollment ? 22 : 20, weight: .bold))
        title.adjustsFontForContentSizeCategory = true
        title.adjustsFontSizeToFitWidth = true
        title.minimumScaleFactor = 0.75
        title.numberOfLines = 2
        title.accessibilityTraits.insert(.header)
        let header = UIStackView(arrangedSubviews: [title])
        header.isLayoutMarginsRelativeArrangement = true
        header.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 8, leading: 10, bottom: 8, trailing: 10)
        header.installGlass(radius: 18)

        scoreLabel.text = isEnrollment ? "Position one face in view" : "Liveness score: —"
        scoreLabel.font = .monospacedDigitSystemFont(ofSize: 18, weight: .semibold)
        scoreLabel.textAlignment = .center
        scoreLabel.textColor = .white
        scoreLabel.numberOfLines = 2

        matchedNameLabel.font = .preferredFont(forTextStyle: .headline)
        matchedNameLabel.adjustsFontForContentSizeCategory = true
        matchedNameLabel.textAlignment = .center
        matchedNameLabel.textColor = UIColor(red: 0.55, green: 1, blue: 0.71, alpha: 1)
        matchedNameLabel.numberOfLines = 2
        matchedNameLabel.isHidden = true

        cameraSwitch.setImage(UIImage(systemName: "arrow.triangle.2.circlepath.camera"), for: .normal)
        cameraSwitch.accessibilityLabel = "Switch camera"
        cameraSwitch.tintColor = .white
        cameraSwitch.installGlass(radius: 16)
        cameraSwitch.isEnabled = false
        cameraSwitch.addTarget(self, action: #selector(switchCamera), for: .touchUpInside)

        let action = isEnrollment ? registerButton : matchDetailsButton
        action.setTitle(isEnrollment ? "Register a face" : "Match details", for: .normal)
        action.setTitleColor(.white, for: .normal)
        action.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        action.titleLabel?.adjustsFontSizeToFitWidth = true
        action.installGlass(radius: 16, tint: UIColor.black.withAlphaComponent(0.40))
        action.isEnabled = false
        action.alpha = 0.45
        action.addTarget(self, action: isEnrollment ? #selector(registerDetectedFace) : #selector(showMatchDetails), for: .touchUpInside)

        let actions = UIStackView(arrangedSubviews: [cameraSwitch, action])
        actions.spacing = 10
        let panel = UIStackView(arrangedSubviews: [matchedNameLabel, scoreLabel, actions])
        panel.axis = .vertical
        panel.spacing = 8
        panel.isLayoutMarginsRelativeArrangement = true
        panel.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12)
        panel.installGlass(radius: 24)

        faceView.isUserInteractionEnabled = true
        [close, header, panel].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            faceView.addSubview($0)
        }
        let safe = faceView.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            close.topAnchor.constraint(equalTo: safe.topAnchor, constant: 10),
            close.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 14),
            close.widthAnchor.constraint(equalToConstant: 44),
            close.heightAnchor.constraint(equalToConstant: 44),
            header.centerYAnchor.constraint(equalTo: close.centerYAnchor),
            header.centerXAnchor.constraint(equalTo: safe.centerXAnchor),
            header.leadingAnchor.constraint(greaterThanOrEqualTo: close.trailingAnchor, constant: 6),
            panel.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
            panel.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
            panel.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -14),
            cameraSwitch.widthAnchor.constraint(equalToConstant: 50),
            cameraSwitch.heightAnchor.constraint(equalToConstant: 50)
        ])
    }

    private func setMatchDetailsEnabled(_ enabled: Bool) {
        matchDetailsButton.isEnabled = enabled
        matchDetailsButton.alpha = enabled ? 1 : 0.45
    }

    @objc private func showMatchDetails() {
        guard matchDetailsButton.isEnabled, sessionIsReadyForPreview else { return }
        invalidateFrames()
        sessionQueue.async { self.session.stopRunning() }
        cameraView.isHidden = true
        faceView.isHidden = true
        resultScroll.setContentOffset(.zero, animated: false)
        resultView.isHidden = false
        setNeedsStatusBarAppearanceUpdate()
        resultScroll.revealTruverion()
        UIAccessibility.post(notification: .screenChanged, argument: resultScroll)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isEnrollment { stopCamera() }
    }

    override func accessibilityPerformEscape() -> Bool {
        closeCamera()
        return true
    }

    private func stopCamera() {
        guard !cameraClosed else { return }
        cameraClosed = true
        invalidateFrames()
        sessionQueue.async { self.session.stopRunning() }
    }

    @objc private func closeCamera() {
        stopCamera()
        dismiss(animated: true)
    }

    private func setRegistrationEnabled(_ enabled: Bool) {
        registerButton.isEnabled = enabled
        registerButton.alpha = enabled ? 1 : 0.48
    }

    @objc private func registerDetectedFace() {
        guard !cameraClosed, !enrollmentRequested, let capture = readyEnrollment,
              capture.generation == frameCameraState().generation,
              ProcessInfo.processInfo.systemUptime - capture.time <= 1 else {
            setRegistrationEnabled(false)
            return
        }
        enrollmentRequested = true
        readyEnrollment = nil
        setRegistrationEnabled(false)
        cameraSwitch.isEnabled = false
        let completion = onEnrollmentCapture
        stopCamera()
        dismiss(animated: true) {
            completion?(capture.template, capture.portrait)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        cameraView.layer.sublayers?.compactMap { $0 as? AVCaptureVideoPreviewLayer }.forEach {
            $0.frame = cameraView.bounds
        }
    }

    private func startCamera(cameraLens: AVCaptureDevice.Position) {
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: cameraLens),
              let input = try? AVCaptureDeviceInput(device: device) else { return }
        let output = AVCaptureVideoDataOutput()
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: captureQueue)
        session.beginConfiguration()
        guard session.canAddInput(input), session.canAddOutput(output) else {
            session.commitConfiguration()
            return
        }
        session.addInput(input)
        session.addOutput(output)
        session.commitConfiguration()

        let preview = AVCaptureVideoPreviewLayer(session: session)
        preview.videoGravity = .resizeAspectFill
        session.startRunning()
        let otherPosition: AVCaptureDevice.Position = cameraLens == .front ? .back : .front
        let hasOtherCamera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: otherPosition) != nil
        DispatchQueue.main.async {
            guard !self.cameraClosed else { return }
            preview.frame = self.cameraView.bounds
            self.cameraView.layer.addSublayer(preview)
            self.updateEnrollmentPreview(position: cameraLens)
            self.resumeFrames(position: cameraLens)
            self.canSwitchCamera = hasOtherCamera
            self.cameraSwitch.isEnabled = hasOtherCamera && self.sessionIsReadyForPreview
        }
    }

    private var sessionIsReadyForPreview: Bool { !cameraClosed && resultView.isHidden }

    @objc private func switchCamera() {
        guard sessionIsReadyForPreview else { return }
        cameraSwitch.isEnabled = false
        setMatchDetailsEnabled(false)
        if isEnrollment {
            readyEnrollment = nil
            setRegistrationEnabled(false)
        }
        scoreLabel.textColor = .white
        scoreLabel.text = "  Switching camera…  "
        faceView.render()
        matchedNameLabel.isHidden = true
        invalidateFrames()
        sessionQueue.async {
            let swapped = self.swapCameraInput()
            let position = (self.session.inputs.first as? AVCaptureDeviceInput)?.device.position
            DispatchQueue.main.async {
                guard !self.cameraClosed else { return }
                self.updateEnrollmentPreview(position: position)
                self.resumeFrames(position: position)
                self.canSwitchCamera = position != nil
                self.cameraSwitch.isEnabled = self.canSwitchCamera
                self.scoreLabel.text = swapped
                    ? (self.isEnrollment ? "  Position one face in the camera  " : "  Liveness score: —  ")
                    : "  Could not switch camera  "
            }
        }
    }

    private func updateEnrollmentPreview(position: AVCaptureDevice.Position?) {
        guard isEnrollment,
              let preview = cameraView.layer.sublayers?.first(where: { $0 is AVCaptureVideoPreviewLayer }) as? AVCaptureVideoPreviewLayer,
              let connection = preview.connection, connection.isVideoMirroringSupported else { return }
        connection.automaticallyAdjustsVideoMirroring = false
        connection.isVideoMirrored = position == .front
    }

    private func swapCameraInput() -> Bool {
        guard let currentInput = session.inputs.first as? AVCaptureDeviceInput else { return false }
        let position: AVCaptureDevice.Position = currentInput.device.position == .front ? .back : .front
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position),
              let input = try? AVCaptureDeviceInput(device: device) else { return false }

        session.beginConfiguration()
        defer { session.commitConfiguration() }
        session.removeInput(currentInput)
        guard session.canAddInput(input) else {
            if session.canAddInput(currentInput) { session.addInput(currentInput) }
            return false
        }
        session.addInput(input)
        return true
    }

    private func invalidateFrames() {
        cameraStateLock.lock()
        defer { cameraStateLock.unlock() }
        cameraGeneration += 1
        activePosition = nil
    }

    private func resumeFrames(position: AVCaptureDevice.Position?) {
        cameraStateLock.lock()
        defer { cameraStateLock.unlock() }
        activePosition = position
    }

    private func frameCameraState() -> (generation: Int, position: AVCaptureDevice.Position?) {
        cameraStateLock.lock()
        defer { cameraStateLock.unlock() }
        return (cameraGeneration, activePosition)
    }

    private func matchHeldForOneSecond(profile: NSManagedObjectID, at time: Double) -> Bool {
        guard time.isFinite else {
            pendingMatch = nil
            return false
        }
        guard let match = pendingMatch, match.profile == profile,
              time >= match.lastFrame, time - match.lastFrame < 1 else {
            pendingMatch = (profile, time, time)
            return false
        }
        pendingMatch = (profile, match.start, time)
        return time - match.start >= 1
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        
        let state = frameCameraState()
        guard let position = state.position else { return }
        if analyzedGeneration != state.generation {
            analyzedGeneration = state.generation
            pendingMatch = nil
            displayedProfile = nil
            enrollmentFrame = nil
        }
        var qualifyingMatch = false
        defer {
            if !qualifyingMatch { pendingMatch = nil }
        }
        
        guard let pixelBuffer: CVPixelBuffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        
        CVPixelBufferLockBaseAddress(pixelBuffer, CVPixelBufferLockFlags.readOnly)
        let ciImage = CIImage(cvPixelBuffer: pixelBuffer)
        
        let cgImage = frameContext.createCGImage(ciImage, from: ciImage.extent)
        CVPixelBufferUnlockBaseAddress(pixelBuffer, CVPixelBufferLockFlags.readOnly)
        guard let cgImage = cgImage else { return }
        let image = UIImage(cgImage: cgImage)

        let upright = image.rotate(radians: .pi / 2)
        if isEnrollment {
            processEnrollmentFrame(upright, generation: state.generation, isFront: position == .front)
            return
        }
        let capturedImage = position == .front ? upright.flipHorizontally() : upright
        let faceBoxes = FaceSDK.faceDetection(capturedImage)
       
        let faces = (faceBoxes as NSArray) as? [FaceBox] ?? []
        let detectedFace = faces.first
        let frameSize = capturedImage.size
        var confirmedName: String?
        defer {
            let name = confirmedName
            DispatchQueue.main.async {
                guard self.frameCameraState().generation == state.generation, self.resultView.isHidden else { return }
                self.scoreLabel.text = detectedFace.map { String(format: "Liveness score: %.3f", $0.liveness) }
                    ?? "Liveness score: —"
                let belowThreshold = detectedFace.map { $0.liveness < self.livenessThreshold } ?? false
                self.scoreLabel.textColor = belowThreshold ? FaceView.lowLivenessColor : .white
                let revealName = self.matchedNameLabel.isHidden && name != nil
                self.matchedNameLabel.text = name.map { "Registered face: " + $0 }
                self.matchedNameLabel.isHidden = name == nil
                self.faceView.render(faces: faces, frameSize: frameSize, matchedName: name)
                if revealName { self.matchedNameLabel.revealTruverion() }
            }
        }

        if recognitionEnabled, faces.count == 1, let faceBox = detectedFace {
            if faceBox.liveness > livenessThreshold {
                let templates = FaceSDK.templateExtraction(capturedImage, faceBox: faceBox)
                
                var maxSimilarity = Float(0)
                var maxSimilarityName = ""
                var maxSimilarityFace: Data? = nil
                var matchedProfile: NSManagedObjectID?
                
                let context = matchContext
                let fetchRequest = NSFetchRequest<NSFetchRequestResult>(entityName: ViewController.ENTITIES_NAME)

                context.performAndWait {
                    do {
                        let persons = try context.fetch(fetchRequest) as? [NSManagedObject] ?? []
                        for person in persons {
                            guard let personTemplates = person.value(forKey: ViewController.ATTRIBUTE_TEMPLATES) as? Data else { continue }
                            let similarity = FaceSDK.similarityCalculation(templates, templates2: personTemplates)
                            if similarity > maxSimilarity {
                                maxSimilarity = similarity
                                matchedProfile = person.objectID
                                maxSimilarityName = person.value(forKey: ViewController.ATTRIBUTE_NAME) as? String ?? "Registered face"
                                maxSimilarityFace = person.value(forKey: ViewController.ATTRIBUTE_FACE) as? Data
                            }
                        }
                    } catch {
                        print("Failed fetching: \(error)")
                    }
                }

                if maxSimilarity > matchingThreshold, let profile = matchedProfile {
                    qualifyingMatch = true
                    let time = CMTimeGetSeconds(CMSampleBufferGetPresentationTimeStamp(sampleBuffer))
                    guard matchHeldForOneSecond(profile: profile, at: time) else { return }
                    confirmedName = maxSimilarityName
                    guard displayedProfile != profile else { return }
                    displayedProfile = profile
                    let enrolledFaceImage = maxSimilarityFace.flatMap { UIImage(data: $0) }
                    let identifiedFaceImage = capturedImage.cropFace(faceBox: faceBox)
                    
                    let similarity = maxSimilarity
                    let profileName = maxSimilarityName
                    DispatchQueue.main.async {
                        guard self.frameCameraState().generation == state.generation else { return }
                        self.enrolledImage.image = enrolledFaceImage
                        self.identifiedImage.image = identifiedFaceImage
                        self.profileLabel.text = profileName
                        self.similarityLabel.text = String(format: "%.1f%%", similarity * 100)
                        self.livenessValue.text = String(format: "%.4f", faceBox.liveness)
                        self.thresholdValue.text = String(format: "Minimum required: %.4f", self.livenessThreshold)
                        self.yawValue.text = String(format: "%+.1f°", faceBox.yaw)
                        self.rollValue.text = String(format: "%+.1f°", faceBox.roll)
                        self.pitchValue.text = String(format: "%+.1f°", faceBox.pitch)
                        self.setMatchDetailsEnabled(true)
                    }
                }
            }
        }
    }
    
    private func processEnrollmentFrame(_ image: UIImage, generation: Int, isFront: Bool) {
        let faces = FaceSDK.faceDetection(image) as NSArray
        let now = ProcessInfo.processInfo.systemUptime
        if faces.count == 1, let face = faces.firstObject as? FaceBox {
            if enrollmentFrame == nil || now - (enrollmentFrame?.time ?? 0) >= 0.30 {
                let template = FaceSDK.templateExtraction(image, faceBox: face)
                let cropped = image.cropFace(faceBox: face)
                let displayed = isFront ? cropped?.flipHorizontally() : cropped
                if !template.isEmpty, let portrait = displayed?.jpegData(compressionQuality: 0.95) {
                    enrollmentFrame = PreparedEnrollment(template: template, portrait: portrait,
                                                         generation: generation, time: now)
                } else {
                    enrollmentFrame = nil
                }
            }
        } else {
            enrollmentFrame = nil
        }

        let prepared = enrollmentFrame
        let detected = faces as? [FaceBox] ?? []
        let faceCount = faces.count
        DispatchQueue.main.async {
            guard !self.cameraClosed, !self.enrollmentRequested,
                  self.frameCameraState().generation == generation else { return }
            self.faceView.render(faces: detected, frameSize: image.size, mirrored: isFront, enrollment: true)
            self.readyEnrollment = prepared
            self.setRegistrationEnabled(prepared != nil)
            if prepared != nil {
                self.scoreLabel.text = "  Ready to register  "
            } else if faceCount > 1 {
                self.scoreLabel.text = "  Keep only one face in the frame  "
            } else {
                self.scoreLabel.text = "  Position one face in the frame  "
            }
        }
    }

    private func configureResult() {
        let palette = ViewController.Palette.self
        let canvas = UIColor(red: 0.95, green: 0.97, blue: 0.96, alpha: 1)
        let muted = UIColor(red: 0.28, green: 0.37, blue: 0.34, alpha: 1)
        let accent = UIColor(red: 0.49, green: 1, blue: 0.77, alpha: 1)
        let accessibilityLayout = traitCollection.preferredContentSizeCategory.isAccessibilityCategory
        func configure(_ label: UILabel, style: UIFont.TextStyle, color: UIColor) -> UILabel {
            label.font = .preferredFont(forTextStyle: style)
            label.textColor = color
            label.adjustsFontForContentSizeCategory = true
            label.numberOfLines = 0
            return label
        }
        func text(_ value: String, _ style: UIFont.TextStyle) -> UILabel {
            let label = UILabel()
            label.text = value
            return configure(label, style: style, color: palette.ink)
        }
        func card(_ views: [UIView], background: UIColor = .white) -> UIStackView {
            let stack = UIStackView(arrangedSubviews: views)
            stack.axis = .vertical
            stack.spacing = 10
            stack.isLayoutMarginsRelativeArrangement = true
            stack.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 16, leading: 16, bottom: 16, trailing: 16)
            stack.backgroundColor = background
            stack.layer.cornerRadius = 22
            if background == .white {
                stack.layer.borderWidth = 1
                stack.layer.borderColor = palette.ink.withAlphaComponent(0.08).cgColor
            }
            return stack
        }
        func portrait(_ image: UIImageView, title: String) -> UIStackView {
            image.contentMode = .scaleAspectFill
            image.clipsToBounds = true
            image.layer.cornerRadius = 18
            image.layer.cornerCurve = .continuous
            image.layer.borderWidth = 1
            image.layer.borderColor = palette.green.withAlphaComponent(0.22).cgColor
            image.backgroundColor = palette.mint
            image.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            image.heightAnchor.constraint(equalTo: image.widthAnchor, multiplier: 0.82).isActive = true
            let caption = text(title, .footnote)
            caption.textColor = muted
            caption.textAlignment = .center
            let column = UIStackView(arrangedSubviews: [image, caption])
            column.axis = .vertical
            column.spacing = 8
            return column
        }
        let badge = UIImageView(image: UIImage(systemName: "checkmark.circle.fill"))
        badge.tintColor = accent
        badge.contentMode = .scaleAspectFit
        badge.widthAnchor.constraint(equalToConstant: 20).isActive = true
        badge.heightAnchor.constraint(equalToConstant: 20).isActive = true
        let title = configure(text("Face matched", .subheadline), style: .subheadline, color: accent)
        let heading = UIStackView(arrangedSubviews: [badge, title])
        heading.spacing = 8
        heading.alignment = .center

        configure(profileLabel, style: .largeTitle, color: .white).font =
            UIFontMetrics(forTextStyle: .largeTitle).scaledFont(for: .systemFont(ofSize: 42, weight: .bold))
        profileLabel.accessibilityTraits.insert(.header)

        let scoreTitle = configure(text("Similarity score", .subheadline), style: .subheadline, color: palette.mint)
        configure(similarityLabel, style: .headline, color: .white).font =
            UIFontMetrics(forTextStyle: .headline).scaledFont(for: .monospacedDigitSystemFont(ofSize: 19, weight: .semibold))
        similarityLabel.setContentCompressionResistancePriority(.required, for: .horizontal)
        let similarity = UIStackView(arrangedSubviews: [scoreTitle, similarityLabel])
        similarity.axis = accessibilityLayout ? .vertical : .horizontal
        similarity.spacing = 8
        let rule = UIView()
        rule.backgroundColor = UIColor.white.withAlphaComponent(0.25)
        rule.heightAnchor.constraint(equalToConstant: 1).isActive = true
        let summary = card([heading, profileLabel, rule, similarity], background: palette.ink)
        summary.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 20, leading: 20, bottom: 20, trailing: 20)
        summary.spacing = 12
        summary.installGradient(colors: [UIColor(red: 0.05, green: 0.16, blue: 0.14, alpha: 1), palette.ink], radius: 22)
        let photos = UIStackView(arrangedSubviews: [
            portrait(identifiedImage, title: "Live capture"),
            portrait(enrolledImage, title: "Registered face")
        ])
        photos.distribution = .fillEqually
        photos.spacing = 12
        let comparison = card([text("Face comparison", .headline), photos])
        func metricValue(_ label: UILabel, style: UIFont.TextStyle, size: CGFloat) -> UILabel {
            configure(label, style: style, color: palette.green).font =
                UIFontMetrics(forTextStyle: style).scaledFont(for: .monospacedDigitSystemFont(ofSize: size, weight: .semibold))
            return label
        }
        func poseTile(_ title: String, value: UILabel) -> UIStackView {
            let caption = text(title, .footnote)
            caption.textAlignment = .center
            value.textAlignment = .center
            let tile = card([caption, metricValue(value, style: .headline, size: 17)], background: palette.background)
            tile.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 12, leading: 5, bottom: 12, trailing: 5)
            return tile
        }
        let liveness = UIStackView(arrangedSubviews: [
            text("Liveness score", .headline),
            metricValue(livenessValue, style: .title2, size: 24),
            configure(thresholdValue, style: .footnote, color: muted)
        ])
        liveness.axis = .vertical
        liveness.spacing = 4
        let pose = UIStackView(arrangedSubviews: [
            poseTile("Yaw", value: yawValue),
            poseTile("Roll", value: rollValue),
            poseTile("Pitch", value: pitchValue)
        ])
        pose.spacing = 8
        pose.distribution = .fillEqually
        if accessibilityLayout {
            pose.axis = .vertical
        }
        let metrics = card([
            text("Match details", .headline),
            liveness,
            text("Head pose", .headline),
            pose
        ])
        let retry = TruverionButton(type: .system)
        retry.setTitle("Try again", for: .normal)
        retry.setTitleColor(.white, for: .normal)
        retry.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        retry.backgroundColor = palette.green
        retry.applyTruverionFinish(accent: palette.green, elevated: true)
        retry.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
        retry.addTarget(self, action: #selector(tryAgain), for: .touchUpInside)
        let close = TruverionButton(type: .system)
        close.setTitle("Back to Home", for: .normal)
        close.applyOutlinedStyle()
        close.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        close.addTarget(self, action: #selector(closeCamera), for: .touchUpInside)

        let actions = UIStackView(arrangedSubviews: [close, retry])
        actions.axis = accessibilityLayout ? .vertical : .horizontal
        actions.distribution = .fillEqually
        actions.spacing = 10
        let footer = card([actions])
        footer.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16)
        footer.layer.cornerRadius = 0
        footer.layer.borderWidth = 0
        footer.translatesAutoresizingMaskIntoConstraints = false
        let content = card([summary, comparison, metrics], background: .clear)
        content.spacing = 14
        resultView.backgroundColor = canvas
        resultScroll.translatesAutoresizingMaskIntoConstraints = false
        content.translatesAutoresizingMaskIntoConstraints = false
        resultView.addSubview(resultScroll)
        resultView.addSubview(footer)
        resultScroll.addSubview(content)
        let guide = resultScroll.contentLayoutGuide
        NSLayoutConstraint.activate([
            resultScroll.topAnchor.constraint(equalTo: resultView.safeAreaLayoutGuide.topAnchor),
            resultScroll.bottomAnchor.constraint(equalTo: footer.topAnchor),
            footer.leadingAnchor.constraint(equalTo: resultView.safeAreaLayoutGuide.leadingAnchor),
            footer.trailingAnchor.constraint(equalTo: resultView.safeAreaLayoutGuide.trailingAnchor),
            footer.bottomAnchor.constraint(equalTo: resultView.safeAreaLayoutGuide.bottomAnchor),
            resultScroll.leadingAnchor.constraint(equalTo: resultView.leadingAnchor),
            resultScroll.trailingAnchor.constraint(equalTo: resultView.trailingAnchor),
            content.topAnchor.constraint(equalTo: guide.topAnchor),
            content.bottomAnchor.constraint(equalTo: guide.bottomAnchor),
            content.leadingAnchor.constraint(equalTo: guide.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: guide.trailingAnchor),
            content.widthAnchor.constraint(equalTo: resultScroll.frameLayoutGuide.widthAnchor)
        ])
    }

    @objc private func tryAgain() {
        setMatchDetailsEnabled(false)
        cameraSwitch.isEnabled = false
        resultView.isHidden = true
        setNeedsStatusBarAppearanceUpdate()
        scoreLabel.textColor = .white
        scoreLabel.text = isEnrollment ? "Position one face in view" : "Liveness score: —"
        faceView.render()
        matchedNameLabel.isHidden = true
        cameraView.isHidden = false
        faceView.isHidden = false
        sessionQueue.async {
            self.session.startRunning()
            let position = (self.session.inputs.first as? AVCaptureDeviceInput)?.device.position
            DispatchQueue.main.async {
                guard !self.cameraClosed else { return }
                self.resumeFrames(position: position)
                self.cameraSwitch.isEnabled = position != nil && self.canSwitchCamera
            }
        }
    }
}
