import UIKit

final class PersonViewCell: UITableViewCell {
    private let portrait = UIImageView()
    private let nameLabel = UILabel()
    private var editHandler: (() -> Void)?
    private var deleteHandler: (() -> Void)?

    override init(style: UITableViewCell.CellStyle, reuseIdentifier: String?) {
        super.init(style: style, reuseIdentifier: reuseIdentifier)
        let palette = ViewController.Palette.self
        selectionStyle = .none
        backgroundColor = .clear

        portrait.contentMode = .scaleAspectFill
        portrait.tintColor = palette.green
        portrait.backgroundColor = palette.mint
        portrait.layer.cornerRadius = 12
        portrait.clipsToBounds = true
        portrait.widthAnchor.constraint(equalToConstant: 52).isActive = true
        portrait.heightAnchor.constraint(equalToConstant: 52).isActive = true
        nameLabel.font = .preferredFont(forTextStyle: .headline)
        nameLabel.adjustsFontForContentSizeCategory = true
        nameLabel.textColor = palette.ink
        nameLabel.numberOfLines = 0
        let profile = UIStackView(arrangedSubviews: [portrait, nameLabel])
        profile.alignment = .center
        profile.spacing = 12

        let edit = action("Edit", symbol: "pencil", color: palette.green, background: palette.mint, selector: #selector(editProfile))
        let remove = action("Delete", symbol: "trash", color: .systemRed,
                            background: UIColor.systemRed.withAlphaComponent(0.08), selector: #selector(deleteProfile))
        let actions = UIStackView(arrangedSubviews: [edit, remove])
        actions.axis = traitCollection.preferredContentSizeCategory.isAccessibilityCategory ? .vertical : .horizontal
        actions.distribution = .fillEqually
        actions.spacing = 10
        let card = UIStackView(arrangedSubviews: [profile, actions])
        card.axis = .vertical
        card.spacing = 12
        card.isLayoutMarginsRelativeArrangement = true
        card.directionalLayoutMargins = NSDirectionalEdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 14)
        card.backgroundColor = .white
        card.layer.cornerRadius = 16
        card.layer.borderWidth = 1
        card.layer.borderColor = palette.green.withAlphaComponent(0.12).cgColor
        card.translatesAutoresizingMaskIntoConstraints = false
        contentView.addSubview(card)
        NSLayoutConstraint.activate([
            card.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 4),
            card.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -8),
            card.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 18),
            card.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -18)
        ])
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
    }

    func configure(name: String, image: UIImage?, edit: @escaping () -> Void, delete: @escaping () -> Void) {
        nameLabel.text = name
        portrait.image = image ?? UIImage(systemName: "person.crop.square")
        editHandler = edit
        deleteHandler = delete
    }

    private func action(_ title: String, symbol: String, color: UIColor, background: UIColor, selector: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.setImage(UIImage(systemName: symbol), for: .normal)
        button.tintColor = color
        button.backgroundColor = background
        button.titleLabel?.font = .preferredFont(forTextStyle: .subheadline)
        button.titleLabel?.adjustsFontForContentSizeCategory = true
        button.titleLabel?.numberOfLines = 0
        button.titleEdgeInsets = UIEdgeInsets(top: 0, left: 4, bottom: 0, right: -4)
        button.layer.cornerRadius = 10
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 44).isActive = true
        button.addTarget(self, action: selector, for: .touchUpInside)
        return button
    }

    @objc private func editProfile() { editHandler?() }
    @objc private func deleteProfile() { deleteHandler?() }
}
