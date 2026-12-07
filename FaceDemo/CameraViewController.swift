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
    private let matchDetailsButton = UIButton(type: .system)
    private let registerButton = UIButton(type: .system)
    private struct PreparedEnrollment {
        let template: Data
        let portrait: Data
        let originalFrame: UIImage
        let isFrontCamera: Bool
        let generation: Int
        let time: TimeInterval
    }
    private var enrollmentFrame: PreparedEnrollment?
    private var readyEnrollment: PreparedEnrollment?
    private var reviewEnrollment: PreparedEnrollment?
    private let reviewPortrait = UIImageView()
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
    private var recognized = false
    private var pendingMatch: (profile: NSManagedObjectID, start: Double, lastFrame: Double)?
    private let cameraSwitch = UIButton(type: .system)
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
        if isEnrollment {
            configureEnrollmentReview()
        } else {
            configureResult()
        }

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
    
    private func configureCameraControls() {
        let close = UIButton(type: .system)
        close.setTitle("Cancel", for: .normal)
        close.setTitleColor(.white, for: .normal)
        close.titleLabel?.font = .preferredFont(forTextStyle: .subheadline)
        close.contentEdgeInsets = UIEdgeInsets(top: 8, left: 14, bottom: 8, right: 14)
        close.setContentHuggingPriority(.required, for: .horizontal)
        close.setContentCompressionResistancePriority(.required, for: .horizontal)
        close.tintColor = .white
        close.backgroundColor = ViewController.Palette.ink.withAlphaComponent(0.96)
        close.layer.cornerRadius = 12
        close.addTarget(self, action: #selector(closeCamera), for: .touchUpInside)

        scoreLabel.text = "  Liveness score: —  "
        scoreLabel.font = .monospacedDigitSystemFont(ofSize: 15, weight: .semibold)
        scoreLabel.textAlignment = .center
        scoreLabel.textColor = .white
        scoreLabel.backgroundColor = close.backgroundColor
        scoreLabel.layer.cornerRadius = 16
        scoreLabel.clipsToBounds = true
        scoreLabel.adjustsFontSizeToFitWidth = true
        cameraSwitch.setImage(UIImage(systemName: "arrow.triangle.2.circlepath.camera") ?? UIImage(systemName: "arrow.clockwise"), for: .normal)
        cameraSwitch.accessibilityLabel = "Switch camera"
        cameraSwitch.tintColor = .white
        cameraSwitch.backgroundColor = ViewController.Palette.green
        cameraSwitch.layer.cornerRadius = 25
        cameraSwitch.isEnabled = false
        cameraSwitch.addTarget(self, action: #selector(switchCamera), for: .touchUpInside)
        faceView.isUserInteractionEnabled = true
        [close, scoreLabel, cameraSwitch].forEach {
            $0.translatesAutoresizingMaskIntoConstraints = false
            faceView.addSubview($0)
        }
        let safe = faceView.safeAreaLayoutGuide
        let title = UILabel()
        title.text = isEnrollment ? "Register a face" : "Liveness + recognition"
        title.textColor = .white
        title.font = .preferredFont(forTextStyle: .headline)
        title.adjustsFontForContentSizeCategory = true
        title.numberOfLines = 2
        title.accessibilityTraits.insert(.header)
        let header = UIStackView(arrangedSubviews: [close, title])
        header.alignment = .center
        header.spacing = 12
        header.translatesAutoresizingMaskIntoConstraints = false
        faceView.addSubview(header)

        let action = isEnrollment ? registerButton : matchDetailsButton
        action.setTitle(isEnrollment ? "Register a face" : "Match details", for: .normal)
        action.setTitleColor(.white, for: .normal)
        action.backgroundColor = ViewController.Palette.green
        action.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        action.titleLabel?.adjustsFontSizeToFitWidth = true
        action.layer.cornerRadius = 12
        action.isEnabled = false
        action.alpha = 0.45
        action.addTarget(self, action: isEnrollment ? #selector(registerDetectedFace) : #selector(showMatchDetails), for: .touchUpInside)

        scoreLabel.text = isEnrollment ? "Position one face in view" : "Liveness score: —"
        scoreLabel.backgroundColor = .clear
        scoreLabel.numberOfLines = 2
        cameraSwitch.backgroundColor = UIColor.white.withAlphaComponent(0.14)
        cameraSwitch.layer.cornerRadius = 12
        let actions = UIStackView(arrangedSubviews: [cameraSwitch, action])
        actions.spacing = 10
        let panel = UIStackView(arrangedSubviews: [scoreLabel, actions])
        panel.axis = .vertical
        panel.spacing = 10
        panel.backgroundColor = ViewController.Palette.ink.withAlphaComponent(0.96)
        panel.layer.cornerRadius = 18
        panel.isLayoutMarginsRelativeArrangement = true
        panel.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 12, leading: 12, bottom: 12, trailing: 12)
        panel.translatesAutoresizingMaskIntoConstraints = false
        faceView.addSubview(panel)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: safe.topAnchor, constant: 10),
            header.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
            header.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
            close.widthAnchor.constraint(greaterThanOrEqualToConstant: 72),
            close.heightAnchor.constraint(equalToConstant: 44),
            panel.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 16),
            panel.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -16),
            panel.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -14),
            scoreLabel.heightAnchor.constraint(greaterThanOrEqualToConstant: 24),
            cameraSwitch.widthAnchor.constraint(equalToConstant: 52),
            cameraSwitch.heightAnchor.constraint(equalToConstant: 52)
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
        UIAccessibility.post(notification: .screenChanged, argument: resultScroll)
    }

    override func viewDidDisappear(_ animated: Bool) {
        super.viewDidDisappear(animated)
        if isEnrollment { stopCamera() }
    }

    override func accessibilityPerformEscape() -> Bool {
        guard isEnrollment else { return super.accessibilityPerformEscape() }
        if reviewEnrollment != nil {
            cancelEnrollmentReview()
        } else {
            closeCamera()
        }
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
        reviewEnrollment = capture
        reviewPortrait.image = capture.isFrontCamera ? capture.originalFrame.flipHorizontally() : capture.originalFrame
        invalidateFrames()
        sessionQueue.async { self.session.stopRunning() }
        cameraView.isHidden = true
        faceView.isHidden = true
        resultView.isHidden = false
        UIAccessibility.post(notification: .screenChanged, argument: reviewPortrait)
    }

    private func configureEnrollmentReview() {
        let palette = ViewController.Palette.self
        resultView.backgroundColor = palette.background
        let title = UILabel()
        title.text = "Review face"
        title.font = .preferredFont(forTextStyle: .title1)
        title.adjustsFontForContentSizeCategory = true
        title.textColor = palette.ink
        title.accessibilityTraits.insert(.header)

        reviewPortrait.contentMode = .scaleAspectFit
        reviewPortrait.backgroundColor = palette.mint
        reviewPortrait.layer.cornerRadius = 18
        reviewPortrait.clipsToBounds = true
        reviewPortrait.isAccessibilityElement = true
        reviewPortrait.accessibilityLabel = "Captured photo preview"
        reviewPortrait.setContentHuggingPriority(.defaultLow, for: .vertical)
        reviewPortrait.setContentCompressionResistancePriority(.defaultLow, for: .vertical)

        let cancel = UIButton(type: .system)
        cancel.setTitle("Cancel", for: .normal)
        cancel.setTitleColor(palette.green, for: .normal)
        cancel.backgroundColor = palette.mint
        cancel.addTarget(self, action: #selector(cancelEnrollmentReview), for: .touchUpInside)

        let save = UIButton(type: .system)
        save.setTitle("Save face", for: .normal)
        save.setTitleColor(.white, for: .normal)
        save.backgroundColor = palette.green
        save.addTarget(self, action: #selector(saveEnrollmentReview), for: .touchUpInside)

        for button in [cancel, save] {
            button.titleLabel?.font = .preferredFont(forTextStyle: .headline)
            button.titleLabel?.adjustsFontForContentSizeCategory = true
            button.layer.cornerRadius = 12
            button.heightAnchor.constraint(greaterThanOrEqualToConstant: 50).isActive = true
        }

        let actions = UIStackView(arrangedSubviews: [cancel, save])
        actions.distribution = .fillEqually
        actions.spacing = 12
        let content = UIStackView(arrangedSubviews: [title, reviewPortrait, actions])
        content.axis = .vertical
        content.spacing = 18
        content.translatesAutoresizingMaskIntoConstraints = false
        resultView.addSubview(content)
        let safe = resultView.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: safe.topAnchor, constant: 20),
            content.leadingAnchor.constraint(equalTo: safe.leadingAnchor, constant: 20),
            content.trailingAnchor.constraint(equalTo: safe.trailingAnchor, constant: -20),
            content.bottomAnchor.constraint(equalTo: safe.bottomAnchor, constant: -20)
        ])
    }

    @objc private func cancelEnrollmentReview() {
        guard reviewEnrollment != nil else { return }
        reviewEnrollment = nil
        reviewPortrait.image = nil
        enrollmentRequested = false
        tryAgain()
    }

    @objc private func saveEnrollmentReview() {
        guard let capture = reviewEnrollment else { return }
        reviewEnrollment = nil
        reviewPortrait.image = nil
        let completion = onEnrollmentCapture
        stopCamera()
        dismiss(animated: false) {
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
        scoreLabel.text = "  Switching camera…  "
        faceView.setFaceBoxes(faceBoxes: NSMutableArray())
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
            enrollmentFrame = nil
            recognized = false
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
       
        let detectedFace = (faceBoxes as NSArray).firstObject as? FaceBox
        let frameSize = capturedImage.size
        DispatchQueue.main.async {
            guard self.frameCameraState().generation == state.generation, self.resultView.isHidden else { return }
            let score = detectedFace.map { String(format: "Liveness score: %.3f", $0.liveness) } ?? "Liveness score: —"
            self.scoreLabel.text = self.matchDetailsButton.isEnabled ? "Match found · " + score : score
            self.faceView.setFrameSize(frameSize: frameSize)
            self.faceView.setFaceBoxes(faceBoxes: faceBoxes)
        }

        if !recognized, recognitionEnabled, faceBoxes.count == 1, let faceBox = detectedFace {
            if(faceBox.liveness > livenessThreshold) {
                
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
                    let enrolledFaceImage = maxSimilarityFace.flatMap { UIImage(data: $0) }
                    let identifiedFaceImage = capturedImage.cropFace(faceBox: faceBox)
                    
                    recognized = true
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
                        self.scoreLabel.text = String(format: "Match found · Liveness score: %.3f", faceBox.liveness)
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
                                                         originalFrame: image, isFrontCamera: isFront,
                                                         generation: generation, time: now)
                } else {
                    enrollmentFrame = nil
                }
            }
        } else {
            enrollmentFrame = nil
        }

        let prepared = enrollmentFrame
        let faceCount = faces.count
        DispatchQueue.main.async {
            guard !self.cameraClosed, !self.enrollmentRequested,
                  self.frameCameraState().generation == generation else { return }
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
            stack.layer.cornerRadius = 16
            return stack
        }
        func portrait(_ image: UIImageView, title: String) -> UIStackView {
            image.contentMode = .scaleAspectFill
            image.clipsToBounds = true
            image.layer.cornerRadius = 12
            image.backgroundColor = palette.mint
            image.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
            image.heightAnchor.constraint(equalToConstant: 112).isActive = true
            let caption = text(title, .footnote)
            caption.textAlignment = .center
            let column = UIStackView(arrangedSubviews: [image, caption])
            column.axis = .vertical
            column.spacing = 8
            return column
        }
        let similarity = card([
            text("Similarity score", .subheadline),
            configure(similarityLabel, style: .largeTitle, color: palette.green)
        ], background: palette.mint)
        let summary = card([
            text("Match result", .largeTitle),
            text("Matched profile", .footnote),
            configure(profileLabel, style: .title2, color: palette.ink),
            similarity
        ])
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
        let liveness = card([
            text("Liveness score", .headline),
            metricValue(livenessValue, style: .title1, size: 30),
            configure(thresholdValue, style: .footnote, color: palette.ink)
        ], background: palette.mint)
        let pose = UIStackView(arrangedSubviews: [
            poseTile("Yaw", value: yawValue),
            poseTile("Roll", value: rollValue),
            poseTile("Pitch", value: pitchValue)
        ])
        pose.spacing = 8
        pose.distribution = .fillEqually
        if traitCollection.preferredContentSizeCategory.isAccessibilityCategory {
            pose.axis = .vertical
        }
        let metrics = card([
            text("Match details", .title2),
            liveness,
            text("Head pose", .headline),
            pose
        ])
        let retry = UIButton(type: .system)
        retry.setTitle("Try again", for: .normal)
        retry.setTitleColor(.white, for: .normal)
        retry.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        retry.backgroundColor = palette.green
        retry.layer.cornerRadius = 12
        retry.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
        retry.addTarget(self, action: #selector(tryAgain), for: .touchUpInside)
        let close = UIButton(type: .system)
        close.setTitle("Back to home", for: .normal)
        close.tintColor = palette.green
        close.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        close.addTarget(self, action: #selector(closeCamera), for: .touchUpInside)

        let content = card([summary, comparison, metrics, retry, close], background: .clear)
        resultView.backgroundColor = palette.background
        resultScroll.translatesAutoresizingMaskIntoConstraints = false
        content.translatesAutoresizingMaskIntoConstraints = false
        resultView.addSubview(resultScroll)
        resultScroll.addSubview(content)
        let guide = resultScroll.contentLayoutGuide
        NSLayoutConstraint.activate([
            resultScroll.topAnchor.constraint(equalTo: resultView.safeAreaLayoutGuide.topAnchor),
            resultScroll.bottomAnchor.constraint(equalTo: resultView.safeAreaLayoutGuide.bottomAnchor),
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
        scoreLabel.text = isEnrollment ? "Position one face in view" : "Liveness score: —"
        faceView.setFaceBoxes(faceBoxes: NSMutableArray())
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
