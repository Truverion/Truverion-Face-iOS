import UIKit
import AVFoundation
import CoreData
import PhotosUI
import ImageIO
import UniformTypeIdentifiers

class ViewController: UIViewController, UIImagePickerControllerDelegate, UINavigationControllerDelegate, UITableViewDataSource, UITableViewDelegate {
    
    static let CORE_DATA_NAME = "Model"
    static let ENTITIES_NAME = "Person"
    static let ATTRIBUTE_NAME = "name"
    static let ATTRIBUTE_FACE = "face"
    static let ATTRIBUTE_TEMPLATES = "templates"

    @IBOutlet weak var personView: UITableView!
    
    
    private var profileStoreError: Error?

    lazy var persistentContainer: NSPersistentContainer = {
        let container = NSPersistentContainer(name: ViewController.CORE_DATA_NAME)
        container.loadPersistentStores { [weak self] _, error in
            self?.profileStoreError = error
        }
        return container
    }()

    
    enum Palette {
        static let green = UIColor(red: 24/255, green: 117/255, blue: 97/255, alpha: 1)
        static let mint = UIColor(red: 228/255, green: 245/255, blue: 238/255, alpha: 1)
        static let background = UIColor(red: 241/255, green: 248/255, blue: 244/255, alpha: 1)
        static let ink = UIColor(red: 23/255, green: 54/255, blue: 47/255, alpha: 1)
    }

    private let enrollmentQueue = DispatchQueue(label: "tech.truverion.face.enrollment", qos: .userInitiated)
    private var enrollmentOverlay: UIView?
    private var homeHeader: UIView?
    private var splashView: UIView?
    private var splashStarted = false
    private var preparedPhotoPicker: UIViewController?
    private var sdkReady = false
    private var showingProfiles = false
    private var registeredProfiles: [NSManagedObject] = []

    override func viewDidLoad() {
        super.viewDidLoad()
        SettingsViewController.setDefaultSettings()
        personView.delegate = self
        personView.dataSource = self
        personView.separatorStyle = .none
        personView.register(PersonViewCell.self, forCellReuseIdentifier: "PersonCell")
        personView.rowHeight = UITableView.automaticDimension
        personView.estimatedRowHeight = 132
        personView.backgroundColor = Palette.background
        view.backgroundColor = Palette.background
        personView.translatesAutoresizingMaskIntoConstraints = false
        let safe = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            personView.topAnchor.constraint(equalTo: safe.topAnchor),
            personView.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            personView.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            personView.bottomAnchor.constraint(equalTo: safe.bottomAnchor)
        ])
        let status = activateSDK()
        sdkReady = status.ready
        homeHeader = makeHeader(status: status)
        personView.tableHeaderView = homeHeader
        installSplashScreen()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if let splash = splashView, !splashStarted {
            splashStarted = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self, weak splash] in
                guard let self = self, let splash = splash else { return }
                let revealHome = {
                    splash.removeFromSuperview()
                    self.splashView = nil
                    self.personView.accessibilityElementsHidden = false
                    self.homeHeader?.revealTruverion()
                }
                if UIAccessibility.isReduceMotionEnabled {
                    revealHome()
                } else {
                    UIView.transition(with: self.view, duration: 0.2, options: .transitionCrossDissolve,
                                      animations: revealHome)
                }
                UIAccessibility.post(notification: .screenChanged, argument: nil)
            }
        }
        preparePhotoPickerWhenIdle()
    }

    private func installSplashScreen() {
        let splash = UIView(frame: view.bounds)
        splash.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        splash.backgroundColor = .white
        splash.accessibilityViewIsModal = true

        let logo = UIImageView(image: UIImage(named: "img_logo"))
        logo.contentMode = .scaleAspectFit
        logo.translatesAutoresizingMaskIntoConstraints = false
        logo.isAccessibilityElement = true
        logo.accessibilityLabel = "Truverion"
        splash.addSubview(logo)
        view.addSubview(splash)
        NSLayoutConstraint.activate([
            logo.centerXAnchor.constraint(equalTo: splash.centerXAnchor),
            logo.centerYAnchor.constraint(equalTo: splash.centerYAnchor),
            logo.widthAnchor.constraint(equalToConstant: 180),
            logo.heightAnchor.constraint(equalToConstant: 44)
        ])
        personView.accessibilityElementsHidden = true
        splashView = splash
    }

    override func didReceiveMemoryWarning() {
        super.didReceiveMemoryWarning()
        preparedPhotoPicker = nil
    }

    private func preparePhotoPickerWhenIdle() {
        guard #available(iOS 14, *), sdkReady, preparedPhotoPicker == nil else { return }
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.viewIfLoaded?.window != nil,
                  self.presentedViewController == nil, self.enrollmentOverlay == nil,
                  self.preparedPhotoPicker == nil else { return }
            let picker = self.makePhotoPicker()
            picker.loadViewIfNeeded()
            self.preparedPhotoPicker = picker
        }
    }

    @available(iOS 14, *)
    private func makePhotoPicker() -> PHPickerViewController {
        var configuration = PHPickerConfiguration()
        configuration.filter = .images
        configuration.selectionLimit = 1
        configuration.preferredAssetRepresentationMode = .current
        let picker = PHPickerViewController(configuration: configuration)
        picker.delegate = self
        return picker
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let header = personView.tableHeaderView, personView.bounds.width > 0 else { return }
        let width = personView.bounds.width
        let height = ceil(header.systemLayoutSizeFitting(
            CGSize(width: width, height: UIView.layoutFittingCompressedSize.height),
            withHorizontalFittingPriority: .required, verticalFittingPriority: .fittingSizeLevel
        ).height)
        if header.frame.size != CGSize(width: width, height: height) {
            header.frame.size = CGSize(width: width, height: height)
            personView.tableHeaderView = header
        }
    }

    private func activateSDK() -> (ready: Bool, activated: Bool, message: String?) {
        guard let url = Bundle.main.url(forResource: "license", withExtension: "txt"),
              let license = try? String(contentsOf: url, encoding: .utf8),
              !license.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return (false, false, "License file missing")
        }
        let activation = FaceSDK.setActivation(license.trimmingCharacters(in: .whitespacesAndNewlines))
        let result = activation == SDK_SUCCESS.rawValue ? FaceSDK.initSDK() : activation
        switch result {
        case SDK_SUCCESS.rawValue: return (true, true, nil)
        case SDK_LICENSE_APPID_ERROR.rawValue: return (false, false, "License does not match this bundle ID")
        case SDK_LICENSE_EXPIRED.rawValue: return (false, false, "License expired")
        case SDK_LICENSE_KEY_ERROR.rawValue: return (false, false, "License key is invalid")
        default:
            return activation == SDK_SUCCESS.rawValue
                ? (false, true, "Face verification is unavailable (\(result)).")
                : (false, false, "License activation failed (\(result)).")
        }
    }

    private func makeHeader(status: (ready: Bool, activated: Bool, message: String?)) -> UIView {
        let logo = UIImageView(image: UIImage(named: "TruverionLight"))
        logo.contentMode = .scaleAspectFit
        logo.accessibilityLabel = "Truverion"
        logo.isAccessibilityElement = true
        let logoRow = UIStackView(arrangedSubviews: [logo, UIView()])
        NSLayoutConstraint.activate([
            logo.widthAnchor.constraint(equalToConstant: 225),
            logo.heightAnchor.constraint(equalToConstant: 48)
        ])
        let license = label(status.activated ? "License: Activated" : "License: Not activated",
                            style: .footnote, color: status.activated ? UIColor(red: 0.43, green: 1, blue: 0.61, alpha: 1) : .systemYellow)
        let licenseIcon = UIImageView(image: UIImage(systemName: status.activated ? "checkmark.shield.fill" : "exclamationmark.shield.fill"))
        licenseIcon.tintColor = license.textColor
        licenseIcon.contentMode = .scaleAspectFit
        licenseIcon.widthAnchor.constraint(equalToConstant: 18).isActive = true
        let licenseRow = UIStackView(arrangedSubviews: [licenseIcon, license])
        licenseRow.spacing = 8
        let licenseBadge = panel([licenseRow], background: UIColor.white.withAlphaComponent(0.10))
        licenseBadge.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 9, leading: 11, bottom: 9, trailing: 11)
        let badgeRow = UIStackView(arrangedSubviews: [licenseBadge, UIView()])
        let hero = panel([
            logoRow,
            label("Face Verification", style: .largeTitle, color: .white),
            label("On-device face recognition and liveness", style: .subheadline, color: Palette.mint),
            badgeRow
        ], background: UIColor(red: 13/255, green: 38/255, blue: 33/255, alpha: 1))
        hero.installGradient(colors: [Palette.ink, UIColor(red: 0.03, green: 0.29, blue: 0.24, alpha: 1)], radius: 24)
        if let message = status.message {
            hero.addArrangedSubview(label(message, style: .footnote, color: Palette.mint))
        }
        let registration = panel([
            label("Register a face", style: .title3),
            label("Take or choose a clear photo with one face.", style: .subheadline),
            action("Open Camera", symbol: "camera", selector: #selector(openEnrollmentCamera),
                   enabled: status.ready, primary: true),
            action("Choose a Photo", symbol: "photo", selector: #selector(choosePhoto), enabled: status.ready)
        ])
        let verification = panel([
            label("Live verification", style: .title3),
            action("Liveness + Recognition", symbol: "faceid", selector: #selector(openCamera),
                   enabled: status.ready, primary: true)
        ])
        let management = panel([
            label("Manage Face Verify", style: .title3),
            action("Registered Faces", symbol: "person.2", selector: #selector(openProfiles)),
            action("Settings", symbol: "gearshape", selector: #selector(openSettings)),
            action("About Truverion", symbol: "book", selector: #selector(openDocumentation))
        ])
        return panel([hero, registration, verification, management,
                      label("Face profiles are stored on this device.", style: .footnote)],
                     background: .clear)
    }

    private func panel(_ views: [UIView], background: UIColor = .white) -> UIStackView {
        let stack = UIStackView(arrangedSubviews: views)
        stack.axis = .vertical
        stack.spacing = 12
        stack.isLayoutMarginsRelativeArrangement = true
        stack.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 16, leading: 18, bottom: 16, trailing: 18)
        stack.backgroundColor = background
        stack.layer.cornerRadius = 18
        if background == .white { stack.applyTruverionFinish(accent: Palette.green, elevated: true) }
        stack.layer.cornerCurve = .continuous
        return stack
    }

    private func label(_ text: String, style: UIFont.TextStyle, color: UIColor = Palette.ink) -> UILabel {
        let label = UILabel()
        label.text = text
        label.textColor = color
        label.font = .preferredFont(forTextStyle: style)
        label.adjustsFontForContentSizeCategory = true
        label.numberOfLines = 0
        return label
    }

    private func action(_ title: String, symbol: String, selector: Selector,
                        enabled: Bool = true, primary: Bool = false) -> UIButton {
        let button = TruverionButton(type: .system)
        button.setTitle(title, for: .normal)
        button.setImage(UIImage(systemName: symbol), for: .normal)
        button.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        button.titleLabel?.adjustsFontForContentSizeCategory = true
        button.titleLabel?.numberOfLines = 0
        button.contentHorizontalAlignment = .leading
        button.contentEdgeInsets = UIEdgeInsets(top: 12, left: 14, bottom: 12, right: 20)
        button.titleEdgeInsets = UIEdgeInsets(top: 0, left: 8, bottom: 0, right: -8)
        button.tintColor = primary && enabled ? .white : Palette.green
        button.backgroundColor = primary && enabled ? Palette.green : Palette.mint
        button.isEnabled = enabled
        button.alpha = enabled ? 1 : 0.55
        button.applyTruverionFinish(accent: Palette.green, elevated: enabled)
        if primary && enabled {
            button.installGradient(colors: [Palette.green, UIColor(red: 0.04, green: 0.33, blue: 0.28, alpha: 1)], radius: 16)
        }
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
        button.addTarget(self, action: selector, for: .touchUpInside)
        return button
    }

    @objc private func openProfiles() {
        showingProfiles = true
        let request = NSFetchRequest<NSManagedObject>(entityName: Self.ENTITIES_NAME)
        request.sortDescriptors = [NSSortDescriptor(key: Self.ATTRIBUTE_NAME, ascending: true)]
        registeredProfiles = (try? persistentContainer.viewContext.fetch(request)) ?? []
        let count = registeredProfiles.count
        let description = count == 0 ? "Register a face from the home screen to get started." :
            "\(count) \(count == 1 ? "profile" : "profiles") stored on this device"
        let title = label("Registered faces", style: .largeTitle, color: .white)
        title.accessibilityTraits.insert(.header)
        let summary = panel([title, label(description, style: .subheadline, color: Palette.mint)], background: Palette.ink)
        personView.tableHeaderView = panel([
            action("Back to Home", symbol: "chevron.left", selector: #selector(closeProfiles)),
            summary
        ], background: .clear)
        reloadProfilesPage()
    }

    @objc private func closeProfiles() {
        view.endEditing(true)
        showingProfiles = false
        registeredProfiles.removeAll()
        personView.tableHeaderView = homeHeader
        reloadProfilesPage()
    }

    private func reloadProfilesPage() {
        personView.reloadData()
        personView.setContentOffset(.zero, animated: false)
        view.setNeedsLayout()
    }

    @objc private func openEnrollmentCamera() {
        guard presentedViewController == nil,
              let camera = storyboard?.instantiateViewController(withIdentifier: "LiveCamera") as? CameraViewController else { return }
        camera.onEnrollmentCapture = { [weak self] template, portrait in
            self?.promptForProfileName(template: template, portrait: portrait)
        }
        camera.modalPresentationStyle = .fullScreen
        present(camera, animated: true)
    }

    @objc private func choosePhoto() {
        if #available(iOS 14, *) {
            let picker = preparedPhotoPicker ?? makePhotoPicker()
            preparedPhotoPicker = nil
            present(picker, animated: true)
            return
        }
        guard UIImagePickerController.isSourceTypeAvailable(.photoLibrary) else {
            showToast(message: "Photo library unavailable")
            return
        }
        openPicker(source: .photoLibrary)
    }

    private func openPicker(source: UIImagePickerController.SourceType) {
        let picker = UIImagePickerController()
        picker.sourceType = source
        picker.delegate = self
        present(picker, animated: true)
    }

    @objc private func openCamera() {
        performSegue(withIdentifier: "camera", sender: self)
    }

    override func prepare(for segue: UIStoryboardSegue, sender: Any?) {
        super.prepare(for: segue, sender: sender)
        if segue.identifier == "camera", let camera = segue.destination as? CameraViewController {
            camera.recognitionEnabled = profileCount() > 0
        } else if segue.identifier == "settings", let settings = segue.destination as? SettingsViewController {
            settings.removeRegisteredFaces = { [weak self] in
                guard let self = self else { throw ProfileStoreError.unavailable }
                return try self.removeAllRegisteredFaces()
            }
        }
    }

    private enum ProfileStoreError: Error {
        case unavailable
    }

    private func removeAllRegisteredFaces() throws -> Int {
        let container = persistentContainer
        if let error = profileStoreError { throw error }
        guard !container.persistentStoreCoordinator.persistentStores.isEmpty else {
            throw ProfileStoreError.unavailable
        }
        let context = container.viewContext
        let request = NSFetchRequest<NSManagedObject>(entityName: Self.ENTITIES_NAME)
        let profiles = try context.fetch(request)
        guard !profiles.isEmpty else { return 0 }

        profiles.forEach { context.delete($0) }
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        registeredProfiles.removeAll()
        if showingProfiles { openProfiles() }
        return profiles.count
    }

    @objc private func openSettings() {
        performSegue(withIdentifier: "settings", sender: self)
    }

    @objc private func openDocumentation() {
        UIApplication.shared.open(URL(string: "https://docs.truverion.tech")!)
    }

    func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey : Any]) {
    
        let image = info[.originalImage] as? UIImage
        picker.dismiss(animated: true) { [weak self] in
            guard let image = image else {
                showToast(message: "Could not read the photo")
                return
            }
            self?.beginEnrollment()
            self?.enroll { image.fixOrientation() }
        }
    }

    private func beginEnrollment() {
        let overlay = UIView(frame: view.bounds)
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        overlay.backgroundColor = Palette.background.withAlphaComponent(0.94)
        overlay.accessibilityViewIsModal = true

        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.color = Palette.green
        spinner.startAnimating()
        let title = label("Registering face…", style: .headline)
        title.textAlignment = .center
        let progress = UIStackView(arrangedSubviews: [spinner, title])
        progress.axis = .vertical
        progress.spacing = 12
        progress.translatesAutoresizingMaskIntoConstraints = false
        overlay.addSubview(progress)
        view.addSubview(overlay)
        NSLayoutConstraint.activate([
            progress.centerYAnchor.constraint(equalTo: overlay.centerYAnchor),
            progress.leadingAnchor.constraint(equalTo: overlay.leadingAnchor, constant: 20),
            progress.trailingAnchor.constraint(equalTo: overlay.trailingAnchor, constant: -20)
        ])
        enrollmentOverlay = overlay
        UIAccessibility.post(notification: .screenChanged, argument: title)
    }

    private func enroll(mirrorPortrait: Bool = false, loadPhoto: @escaping () -> UIImage?) {
        enrollmentQueue.async { [weak self] in
            let result = autoreleasepool { () -> EnrollmentResult in
                guard let photo = loadPhoto(), photo.cgImage != nil else {
                    return .failure("Could not read the photo")
                }
                let faces = FaceSDK.faceDetection(photo) as NSArray
                guard faces.count == 1, let face = faces.firstObject as? FaceBox else {
                    return .failure(faces.count == 0 ? "No face found. Try a clearer photo." : "Use a photo with one face.")
                }
                let template = FaceSDK.templateExtraction(photo, faceBox: face)
                guard !template.isEmpty, let facePortrait = photo.cropFace(faceBox: face) else {
                    return .failure("Could not register this face. Try another photo.")
                }
                let displayPortrait = mirrorPortrait ? facePortrait.flipHorizontally() : facePortrait
                guard let portrait = displayPortrait.jpegData(compressionQuality: 0.95) else {
                    return .failure("Could not register this face. Try another photo.")
                }
                return .success(template: template, portrait: portrait)
            }
            DispatchQueue.main.async { self?.finishEnrollment(result) }
        }
    }

    private enum EnrollmentResult {
        case success(template: Data, portrait: Data)
        case failure(String)
    }

    private func finishEnrollment(_ result: EnrollmentResult) {
        enrollmentOverlay?.removeFromSuperview()
        enrollmentOverlay = nil
        preparePhotoPickerWhenIdle()
        switch result {
        case let .success(template, portrait):
            promptForProfileName(template: template, portrait: portrait)
        case let .failure(message):
            showToast(message: message)
        }
    }

    private func promptForProfileName(template: Data, portrait: Data) {
        guard let photo = UIImage(data: portrait) else {
            showToast(message: "Could not display the face photo")
            return
        }
        let dialog = FaceNameViewController(photo: photo) { [weak self] name in
            self?.saveProfile(template: template, portrait: portrait, name: name)
        }
        present(dialog, animated: true)
    }

    private func saveProfile(template: Data, portrait: Data, name: String) {
        let context = persistentContainer.viewContext
        let profile = NSEntityDescription.insertNewObject(forEntityName: Self.ENTITIES_NAME, into: context)
        profile.setValue(name, forKey: Self.ATTRIBUTE_NAME)
        profile.setValue(template, forKey: Self.ATTRIBUTE_TEMPLATES)
        profile.setValue(portrait, forKey: Self.ATTRIBUTE_FACE)
        do {
            try context.save()
            personView.reloadData()
            showToast(message: "Face registered")
        } catch {
            context.delete(profile)
            showToast(message: "Could not save the face profile")
        }
    }

    func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
        dismiss(animated: true, completion: nil)
    }
    
    // UITableViewDataSource methods
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        showingProfiles ? registeredProfiles.count : 0
    }

    private func profileCount() -> Int {
        let request = NSFetchRequest<NSFetchRequestResult>(entityName: Self.ENTITIES_NAME)
        return (try? persistentContainer.viewContext.count(for: request)) ?? 0
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView.dequeueReusableCell(withIdentifier: "PersonCell", for: indexPath) as! PersonViewCell
        let profile = registeredProfiles[indexPath.row]
        let name = profile.value(forKey: Self.ATTRIBUTE_NAME) as? String ?? "Registered face"
        let portrait = (profile.value(forKey: Self.ATTRIBUTE_FACE) as? Data).flatMap { UIImage(data: $0) }
        cell.configure(name: name, image: portrait, edit: { [weak self] in
            self?.renameProfile(profile, currentName: name)
        }, delete: { [weak self] in
            self?.removeProfile(profile, name: name)
        })
        return cell
    }

    private func renameProfile(_ profile: NSManagedObject, currentName: String) {
        let alert = UIAlertController(title: "Edit profile name", message: nil, preferredStyle: .alert)
        alert.addTextField { $0.text = currentName }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak self, weak alert] _ in
            guard let self = self, let input = alert?.textFields?.first?.text else { return }
            let name = input.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else {
                showToast(message: "Enter a profile name")
                return
            }
            guard name != currentName else { return }
            let existingName = self.registeredProfiles.contains {
                ($0.value(forKey: ViewController.ATTRIBUTE_NAME) as? String) == name
            }
            guard !existingName else {
                showToast(message: "That profile name is already in use")
                return
            }
            profile.setValue(name, forKey: ViewController.ATTRIBUTE_NAME)
            self.saveProfileChanges()
        })
        present(alert, animated: true)
    }

    private func removeProfile(_ profile: NSManagedObject, name: String) {
        let alert = UIAlertController(title: "Delete profile?", message: "The saved face for \(name) will be removed.", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Delete", style: .destructive) { [weak self] _ in
            guard let self = self else { return }
            self.persistentContainer.viewContext.delete(profile)
            self.saveProfileChanges()
        })
        present(alert, animated: true)
    }

    private func saveProfileChanges() {
        let context = persistentContainer.viewContext
        do {
            try context.save()
            openProfiles()
        } catch {
            context.rollback()
            showToast(message: "Could not save profile changes")
        }
    }
}


@available(iOS 14, *)
extension ViewController: PHPickerViewControllerDelegate {
    func picker(_ picker: PHPickerViewController, didFinishPicking results: [PHPickerResult]) {
        picker.dismiss(animated: true) { [weak self] in
            guard let self = self else { return }
            guard let provider = results.first?.itemProvider else {
                self.preparePhotoPickerWhenIdle()
                return
            }
            self.beginEnrollment()
            let imageType = provider.registeredTypeIdentifiers.first {
                UTType($0)?.conforms(to: .image) == true
            } ?? UTType.image.identifier
            provider.loadFileRepresentation(forTypeIdentifier: imageType) { [weak self] url, _ in
                // The provider's temporary file is valid only inside this callback.
                if let url = url,
                   let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
                   let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                       kCGImageSourceCreateThumbnailFromImageAlways: true,
                       kCGImageSourceCreateThumbnailWithTransform: true,
                       kCGImageSourceThumbnailMaxPixelSize: 2560
                   ] as CFDictionary) {
                    let photo = UIImage(cgImage: image)
                    self?.enroll { photo }
                } else {
                    provider.loadObject(ofClass: UIImage.self) { [weak self] object, _ in
                        self?.enroll { (object as? UIImage)?.fixOrientation() }
                    }
                }
            }
        }
    }
}

class TruverionButton: UIButton {
    func applyOutlinedStyle() {
        let palette = ViewController.Palette.self
        tintColor = palette.green
        setTitleColor(palette.green, for: .normal)
        backgroundColor = palette.background
        layer.cornerRadius = 14
        layer.cornerCurve = .continuous
        layer.borderWidth = 1.5
        layer.borderColor = palette.green.withAlphaComponent(0.75).cgColor
        titleLabel?.font = .preferredFont(forTextStyle: .headline)
        titleLabel?.adjustsFontForContentSizeCategory = true
        titleLabel?.adjustsFontSizeToFitWidth = true
        titleLabel?.minimumScaleFactor = 0.75
        contentEdgeInsets = UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
    }

    override var isHighlighted: Bool {
        didSet {
            guard oldValue != isHighlighted, !UIAccessibility.isReduceMotionEnabled else { return }
            UIView.animate(withDuration: 0.18, delay: 0, options: [.beginFromCurrentState, .allowUserInteraction]) {
                self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.97, y: 0.97) : .identity
            }
        }
    }
}

private final class TruverionGradientView: UIView {
    override class var layerClass: AnyClass { CAGradientLayer.self }
}

extension UIView {
    func installGlass(radius: CGFloat, tint: UIColor = UIColor.black.withAlphaComponent(0.27)) {
        let glass = UIVisualEffectView(effect: UIBlurEffect(style: .systemUltraThinMaterialDark))
        glass.contentView.backgroundColor = tint
        glass.layer.cornerRadius = radius
        glass.layer.cornerCurve = .continuous
        glass.layer.borderWidth = 1
        glass.layer.borderColor = UIColor.white.withAlphaComponent(0.30).cgColor
        glass.clipsToBounds = true
        installDecoration(glass)
    }

    func installGradient(colors: [UIColor], radius: CGFloat) {
        let surface = TruverionGradientView()
        guard let gradient = surface.layer as? CAGradientLayer else { return }
        gradient.colors = colors.map { $0.cgColor }
        gradient.startPoint = CGPoint(x: 0, y: 0)
        gradient.endPoint = CGPoint(x: 1, y: 1)
        gradient.cornerRadius = radius
        gradient.cornerCurve = .continuous
        layer.cornerRadius = radius
        layer.cornerCurve = .continuous
        installDecoration(surface)
    }

    private func installDecoration(_ decoration: UIView) {
        decoration.isUserInteractionEnabled = false
        decoration.accessibilityElementsHidden = true
        decoration.translatesAutoresizingMaskIntoConstraints = false
        insertSubview(decoration, at: 0)
        if let button = self as? UIButton {
            if let image = button.imageView { bringSubviewToFront(image) }
            if let title = button.titleLabel { bringSubviewToFront(title) }
        }
        NSLayoutConstraint.activate([
            decoration.topAnchor.constraint(equalTo: topAnchor),
            decoration.bottomAnchor.constraint(equalTo: bottomAnchor),
            decoration.leadingAnchor.constraint(equalTo: leadingAnchor),
            decoration.trailingAnchor.constraint(equalTo: trailingAnchor)
        ])
    }

    func applyTruverionFinish(accent: UIColor, elevated: Bool) {
        layer.cornerRadius = 16
        layer.cornerCurve = .continuous
        layer.borderWidth = 1
        layer.borderColor = accent.withAlphaComponent(0.18).cgColor
        layer.shadowColor = accent.cgColor
        layer.shadowOpacity = elevated ? 0.15 : 0
        layer.shadowRadius = 10
        layer.shadowOffset = CGSize(width: 0, height: 4)
    }

    func revealTruverion() {
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        let translation = CABasicAnimation(keyPath: "transform.translation.y")
        translation.fromValue = 12
        translation.toValue = 0
        translation.duration = 0.34
        translation.timingFunction = CAMediaTimingFunction(name: .easeOut)
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0
        fade.toValue = 1
        fade.duration = 0.25
        layer.add(translation, forKey: "truverionEntrance")
        layer.add(fade, forKey: "truverionFade")
    }
}

private final class FaceNameViewController: UIViewController {
    private let photo: UIImage
    private let register: (String) -> Void
    private let nameField = UITextField()
    private let registerButton = TruverionButton(type: .system)

    init(photo: UIImage, register: @escaping (String) -> Void) {
        self.photo = photo
        self.register = register
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .overFullScreen
        modalTransitionStyle = .crossDissolve
    }

    required init?(coder: NSCoder) { return nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.accessibilityViewIsModal = true
        let palette = ViewController.Palette.self
        let blur = UIVisualEffectView(effect: UIBlurEffect(style: .systemMaterial))
        let scroll = UIScrollView()
        scroll.keyboardDismissMode = .interactive
        let photoView = UIImageView(image: photo)
        photoView.contentMode = .scaleAspectFill
        photoView.clipsToBounds = true
        photoView.layer.cornerRadius = 20
        photoView.accessibilityLabel = "Face to register"
        photoView.isAccessibilityElement = true
        let photoRow = UIView()
        photoView.translatesAutoresizingMaskIntoConstraints = false
        photoRow.addSubview(photoView)

        let heading = UILabel()
        heading.text = "Name this face"
        heading.textAlignment = .center
        heading.textColor = palette.ink
        heading.font = .preferredFont(forTextStyle: .title2)
        heading.adjustsFontForContentSizeCategory = true
        heading.numberOfLines = 0
        heading.accessibilityTraits.insert(.header)

        nameField.placeholder = "Name"
        nameField.accessibilityLabel = "Face profile name"
        nameField.borderStyle = .roundedRect
        nameField.autocapitalizationType = .words
        nameField.clearButtonMode = .whileEditing
        nameField.returnKeyType = .done
        nameField.addTarget(self, action: #selector(nameChanged), for: .editingChanged)
        nameField.addTarget(self, action: #selector(confirmName), for: .editingDidEndOnExit)

        let cancel = TruverionButton(type: .system)
        cancel.setTitle("Cancel", for: .normal)
        cancel.applyOutlinedStyle()
        cancel.addTarget(self, action: #selector(cancelName), for: .touchUpInside)
        registerButton.setTitle("Register", for: .normal)
        registerButton.setTitleColor(.white, for: .normal)
        registerButton.backgroundColor = palette.green
        registerButton.layer.cornerRadius = 12
        registerButton.addTarget(self, action: #selector(confirmName), for: .touchUpInside)
        nameChanged()
        let actions = UIStackView(arrangedSubviews: [cancel, registerButton])
        actions.spacing = 10
        actions.distribution = .fillEqually
        let card = UIStackView(arrangedSubviews: [photoRow, heading, nameField, actions])
        card.axis = .vertical
        card.spacing = 14
        card.isLayoutMarginsRelativeArrangement = true
        card.layoutMargins = UIEdgeInsets(top: 18, left: 18, bottom: 18, right: 18)
        card.backgroundColor = .white
        card.applyTruverionFinish(accent: palette.green, elevated: true)

        for subview in [blur, scroll] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            view.addSubview(subview)
        }
        card.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(card)
        let content = scroll.contentLayoutGuide
        let frame = scroll.frameLayoutGuide
        let center = card.centerYAnchor.constraint(equalTo: frame.centerYAnchor)
        center.priority = .defaultLow
        let preferredWidth = card.widthAnchor.constraint(equalToConstant: 340)
        preferredWidth.priority = .defaultHigh
        let bottom = keyboardSafeBottom()
        let viewportHeight = content.heightAnchor.constraint(equalTo: frame.heightAnchor)
        viewportHeight.priority = .defaultHigh
        NSLayoutConstraint.activate([
            blur.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            blur.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            blur.topAnchor.constraint(equalTo: view.topAnchor),
            blur.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: bottom),
            content.widthAnchor.constraint(equalTo: frame.widthAnchor),
            card.centerXAnchor.constraint(equalTo: content.centerXAnchor),
            card.topAnchor.constraint(greaterThanOrEqualTo: content.topAnchor, constant: 16),
            card.bottomAnchor.constraint(lessThanOrEqualTo: content.bottomAnchor, constant: -16),
            scroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 1),
            card.widthAnchor.constraint(lessThanOrEqualTo: frame.widthAnchor, constant: -32),
            preferredWidth, viewportHeight, center,
            photoView.centerXAnchor.constraint(equalTo: photoRow.centerXAnchor),
            photoView.topAnchor.constraint(equalTo: photoRow.topAnchor),
            photoView.bottomAnchor.constraint(equalTo: photoRow.bottomAnchor),
            photoView.widthAnchor.constraint(equalToConstant: 94),
            photoView.heightAnchor.constraint(equalToConstant: 94),
            nameField.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            actions.heightAnchor.constraint(greaterThanOrEqualToConstant: 46)
        ])
    }

    private func keyboardSafeBottom() -> NSLayoutYAxisAnchor {
        if #available(iOS 15.0, *) { return view.keyboardLayoutGuide.topAnchor }
        return view.safeAreaLayoutGuide.bottomAnchor
    }

    private var trimmedName: String {
        (nameField.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    @objc private func nameChanged() {
        registerButton.isEnabled = !trimmedName.isEmpty
        registerButton.alpha = registerButton.isEnabled ? 1 : 0.45
    }

    @objc private func confirmName() {
        let name = trimmedName
        guard !name.isEmpty else {
            nameField.becomeFirstResponder()
            return
        }
        view.isUserInteractionEnabled = false
        dismiss(animated: true) { self.register(name) }
    }

    @objc private func cancelName() {
        dismiss(animated: true)
    }
}
