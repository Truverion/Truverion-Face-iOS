import UIKit

class SettingsViewController: UIViewController {
    static let LIVENESS_THRESHOLD_DEFAULT: Float = 0.7
    static let MATCHING_THRESHOLD_DEFAULT: Float = 0.8

    var removeRegisteredFaces: (() throws -> Int)?

    private let removalStatus = UILabel()
    private let matchingValue = UILabel()
    private let livenessValue = UILabel()
    private var palette: ViewController.Palette.Type { ViewController.Palette.self }

    static func setDefaultSettings() {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: "default_changed") else { return }
        defaults.set(LIVENESS_THRESHOLD_DEFAULT, forKey: "liveness_threshold")
        defaults.set(MATCHING_THRESHOLD_DEFAULT, forKey: "matching_threshold")
        defaults.set(true, forKey: "default_changed")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        Self.setDefaultSettings()
        view.backgroundColor = palette.background

        let matching = thresholdControl("Matching threshold", key: "matching_threshold", value: matchingValue)
        let liveness = thresholdControl("Liveness threshold", key: "liveness_threshold", value: livenessValue)
        removalStatus.font = .preferredFont(forTextStyle: .footnote)
        removalStatus.adjustsFontForContentSizeCategory = true
        removalStatus.numberOfLines = 0
        removalStatus.isHidden = true
        let headingLabel = label("Settings", style: .largeTitle)
        headingLabel.textColor = .white
        let heading = stack([headingLabel], inset: 20, background: palette.ink)
        heading.installGradient(colors: [palette.ink, palette.green], radius: 22)
        let content = stack([
            button("Back to Home", symbol: "chevron.left") { [weak self] in self?.close() },
            heading,
            stack([
                label("Verification", style: .title2),
                matching,
                thresholdHint("Minimum score to match a face."),
                liveness,
                thresholdHint("Minimum score for a live face."),
                button("Reset thresholds", symbol: "arrow.counterclockwise") { [weak self] in self?.reset() }
            ], inset: 16, background: .white),
            stack([
                label("Stored profiles", style: .title2),
                label("Registered faces are stored on this device.", style: .subheadline),
                button("Remove registered faces", symbol: "trash", destructive: true) { [weak self] in self?.confirmRemoval() },
                removalStatus
            ], inset: 16, background: .white)
        ], inset: 18)
        let scroll = UIScrollView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        content.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)
        scroll.addSubview(content)
        let safe = view.safeAreaLayoutGuide
        let guide = scroll.contentLayoutGuide
        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: safe.topAnchor),
            scroll.bottomAnchor.constraint(equalTo: safe.bottomAnchor),
            scroll.leadingAnchor.constraint(equalTo: safe.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: safe.trailingAnchor),
            content.topAnchor.constraint(equalTo: guide.topAnchor),
            content.bottomAnchor.constraint(equalTo: guide.bottomAnchor),
            content.leadingAnchor.constraint(equalTo: guide.leadingAnchor),
            content.trailingAnchor.constraint(equalTo: guide.trailingAnchor),
            content.widthAnchor.constraint(equalTo: scroll.frameLayoutGuide.widthAnchor)
        ])
        refreshThresholds()
    }

    private func label(_ text: String, style: UIFont.TextStyle) -> UILabel {
        let label = UILabel()
        label.text = text
        label.textColor = palette.ink
        label.font = .preferredFont(forTextStyle: style)
        label.numberOfLines = 0
        label.adjustsFontForContentSizeCategory = true
        return label
    }

    private func thresholdHint(_ text: String) -> UILabel {
        let hint = label(text, style: .footnote)
        hint.numberOfLines = 1
        hint.adjustsFontSizeToFitWidth = true
        hint.minimumScaleFactor = 0.75
        return hint
    }

    private func stack(_ views: [UIView], inset: CGFloat, background: UIColor = .clear) -> UIStackView {
        let stack = UIStackView(arrangedSubviews: views)
        stack.axis = .vertical
        stack.spacing = 12
        stack.isLayoutMarginsRelativeArrangement = true
        stack.directionalLayoutMargins = NSDirectionalEdgeInsets(top: inset, leading: inset, bottom: inset, trailing: inset)
        stack.backgroundColor = background
        if background == .white { stack.applyTruverionFinish(accent: palette.green, elevated: true) }
        return stack
    }

    private func button(_ title: String, symbol: String, destructive: Bool = false,
                        handler: @escaping () -> Void) -> UIButton {
        let button = SettingsButton(type: .system)
        button.setTitle(title, for: .normal)
        button.setImage(UIImage(systemName: symbol), for: .normal)
        button.tintColor = destructive ? .systemRed : palette.green
        button.backgroundColor = destructive ? UIColor.systemRed.withAlphaComponent(0.08) : palette.mint
        button.contentHorizontalAlignment = .leading
        button.contentEdgeInsets = UIEdgeInsets(top: 12, left: 12, bottom: 12, right: 20)
        button.titleEdgeInsets = UIEdgeInsets(top: 0, left: 8, bottom: 0, right: -8)
        button.titleLabel?.font = .preferredFont(forTextStyle: .headline)
        button.titleLabel?.adjustsFontForContentSizeCategory = true
        button.titleLabel?.numberOfLines = 0
        button.applyTruverionFinish(accent: destructive ? .systemRed : palette.green, elevated: !destructive)
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 48).isActive = true
        button.handler = handler
        button.addTarget(button, action: #selector(SettingsButton.activate), for: .touchUpInside)
        return button
    }

    private func thresholdControl(_ title: String, key: String, value: UILabel) -> UIStackView {
        value.textColor = palette.green
        value.font = UIFontMetrics(forTextStyle: .title2).scaledFont(for: .monospacedDigitSystemFont(ofSize: 22, weight: .semibold))
        value.adjustsFontForContentSizeCategory = true
        value.accessibilityLabel = title
        return stack([value, button(title, symbol: "slider.horizontal.3") { [weak self] in
            self?.editThreshold(title, key: key)
        }], inset: 0)
    }

    private func refreshThresholds() {
        let defaults = UserDefaults.standard
        matchingValue.text = formatted(defaults.float(forKey: "matching_threshold"))
        livenessValue.text = formatted(defaults.float(forKey: "liveness_threshold"))
    }

    private func formatted(_ value: Float) -> String {
        String(format: "%.2f", value)
    }

    private func editThreshold(_ title: String, key: String) {
        let alert = UIAlertController(title: title, message: "Enter a score from 0 to 1.", preferredStyle: .alert)
        alert.addTextField { field in
            field.keyboardType = .decimalPad
            field.text = self.formatted(UserDefaults.standard.float(forKey: key))
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Save", style: .default) { [weak self, weak alert] _ in
            let input = alert?.textFields?.first?.text ?? ""
            guard let value = Float(input.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")),
                  (0...1).contains(value) else {
                showToast(message: "Enter a value from 0 to 1")
                return
            }
            UserDefaults.standard.set(value, forKey: key)
            self?.refreshThresholds()
        })
        present(alert, animated: true)
    }

    private func reset() {
        let alert = UIAlertController(title: "Reset thresholds?", message: "Restore matching to 0.80 and liveness to 0.70.", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Reset", style: .default) { [weak self] _ in
            UserDefaults.standard.set(false, forKey: "default_changed")
            SettingsViewController.setDefaultSettings()
            self?.refreshThresholds()
        })
        present(alert, animated: true)
    }

    private func confirmRemoval() {
        let alert = UIAlertController(title: "Remove all registered faces?", message: "This deletes the saved photos and face templates from this device.", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Remove all", style: .destructive) { [weak self] _ in
            guard let self = self, let remove = self.removeRegisteredFaces else { return }
            do {
                let count = try remove()
                self.showRemovalStatus(count == 0 ? "No registered faces to remove." : "Registered faces removed.")
            } catch {
                self.showRemovalStatus("Could not remove registered faces.", failed: true)
            }
        })
        present(alert, animated: true)
    }

    private func showRemovalStatus(_ message: String, failed: Bool = false) {
        removalStatus.text = message
        removalStatus.textColor = failed ? .systemRed : palette.green
        removalStatus.isHidden = false
        UIAccessibility.post(notification: .announcement, argument: message)
    }

    private func close() {
        dismiss(animated: true)
    }
}

private final class SettingsButton: TruverionButton {
    var handler: (() -> Void)?
    @objc func activate() { handler?() }
}
