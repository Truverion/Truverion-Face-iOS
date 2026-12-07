import UIKit

class FaceView: UIView {
    static let lowLivenessColor = UIColor(red: 1, green: 0.28, blue: 0.32, alpha: 1)
    private var faces: [FaceBox] = []
    private var frameSize: CGSize = .zero
    private var mirrored = false
    private var enrollment = false
    private var matchedName: String?

    func render(faces: [FaceBox] = [], frameSize: CGSize = .zero,
                mirrored: Bool = false, enrollment: Bool = false, matchedName: String? = nil) {
        self.faces = faces
        self.frameSize = frameSize
        self.mirrored = mirrored
        self.enrollment = enrollment
        self.matchedName = matchedName
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext(),
              frameSize.width > 0, frameSize.height > 0 else { return }
        let scale = max(bounds.width / frameSize.width, bounds.height / frameSize.height)
        let offset = CGPoint(x: (bounds.width - frameSize.width * scale) / 2,
                             y: (bounds.height - frameSize.height * scale) / 2)
        let threshold = UserDefaults.standard.float(forKey: "liveness_threshold")
        for face in faces {
            let x = mirrored ? frameSize.width - CGFloat(face.x2) - 1 : CGFloat(face.x1)
            let frame = CGRect(x: offset.x + x * scale,
                               y: offset.y + CGFloat(face.y1) * scale,
                               width: CGFloat(face.x2 - face.x1 + 1) * scale,
                               height: CGFloat(face.y2 - face.y1 + 1) * scale)
            let outline = frame.intersection(bounds.insetBy(dx: 4, dy: 4))
            guard !outline.isNull, outline.width > 8, outline.height > 8 else { continue }
            let color: UIColor
            if matchedName != nil {
                color = UIColor(red: 0.20, green: 1, blue: 0.44, alpha: 1)
            } else if enrollment {
                color = UIColor(red: 1, green: 0.83, blue: 0.14, alpha: 1)
            } else {
                color = face.liveness >= threshold ? UIColor(red: 0.42, green: 0.93, blue: 0.89, alpha: 1) : Self.lowLivenessColor
            }
            context.saveGState()
            context.setShadow(offset: .zero, blur: 5, color: UIColor.black.withAlphaComponent(0.75).cgColor)
            color.setStroke()
            let path = UIBezierPath(roundedRect: outline, cornerRadius: 9)
            path.lineWidth = matchedName == nil ? 1.5 : 2.5
            path.stroke()
            context.restoreGState()

            if let name = matchedName {
                let font = UIFont.systemFont(ofSize: 13, weight: .bold)
                let height: CGFloat = 24
                let width = min(ceil((name as NSString).size(withAttributes: [.font: font]).width) + 18,
                                bounds.maxX - outline.minX - 4)
                let badge = CGRect(x: outline.minX, y: max(safeAreaInsets.top + 60, outline.minY - height - 4),
                                   width: width, height: height)
                UIColor(red: 0.02, green: 0.33, blue: 0.16, alpha: 0.94).setFill()
                UIBezierPath(roundedRect: badge, cornerRadius: 8).fill()
                let paragraph = NSMutableParagraphStyle()
                paragraph.lineBreakMode = .byTruncatingTail
                (name as NSString).draw(with: badge.insetBy(dx: 9, dy: 4),
                                        options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine],
                                        attributes: [.font: font, .foregroundColor: UIColor.white,
                                                     .paragraphStyle: paragraph], context: nil)
            }
        }
    }
}
