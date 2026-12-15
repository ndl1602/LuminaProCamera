import UIKit

/// Renders Leica-style & Polaroid EXIF border frames onto captured photos.
enum FrameRenderer {
    static func apply(frame: FrameStyle, to image: UIImage, exif: PhotoExifMetadata) -> UIImage {
        guard frame != .none else { return image }

        let imgW = image.size.width
        let imgH = image.size.height
        let shortEdge = min(imgW, imgH)

        let sidePad: CGFloat
        let topPad: CGFloat
        let bottomPad: CGFloat
        let bgColor: UIColor
        let primaryText: UIColor
        let secondaryText: UIColor

        switch frame {
        case .none:
            return image
        case .leicaWhite:
            sidePad = shortEdge * 0.038
            topPad = shortEdge * 0.038
            bottomPad = shortEdge * 0.145
            bgColor = .white
            primaryText = UIColor(white: 0.08, alpha: 1.0)
            secondaryText = UIColor(white: 0.42, alpha: 1.0)
        case .leicaDark:
            sidePad = shortEdge * 0.038
            topPad = shortEdge * 0.038
            bottomPad = shortEdge * 0.145
            bgColor = UIColor(red: 0.07, green: 0.07, blue: 0.08, alpha: 1.0)
            primaryText = UIColor(white: 0.96, alpha: 1.0)
            secondaryText = UIColor(white: 0.58, alpha: 1.0)
        case .polaroid:
            sidePad = shortEdge * 0.065
            topPad = shortEdge * 0.065
            bottomPad = shortEdge * 0.24
            bgColor = UIColor(red: 0.98, green: 0.975, blue: 0.96, alpha: 1.0)
            primaryText = UIColor(white: 0.12, alpha: 1.0)
            secondaryText = UIColor(white: 0.45, alpha: 1.0)
        }

        let canvasSize = CGSize(width: imgW + sidePad * 2, height: imgH + topPad + bottomPad)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: canvasSize, format: format)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            bgColor.setFill()
            cg.fill(CGRect(origin: .zero, size: canvasSize))

            // Draw main photo
            let photoRect = CGRect(x: sidePad, y: topPad, width: imgW, height: imgH)
            image.draw(in: photoRect)

            // Subtle inner hairline for Polaroid
            if frame == .polaroid {
                UIColor(white: 0.85, alpha: 1.0).setStroke()
                cg.setLineWidth(max(1.0, shortEdge * 0.0015))
                cg.stroke(photoRect)
            }

            let footerTop = topPad + imgH
            let footerCenterY = footerTop + bottomPad * 0.5

            if frame == .polaroid {
                // Centered Polaroid signature caption
                let titleFont = UIFont.systemFont(ofSize: shortEdge * 0.034, weight: .semibold)
                let subFont = UIFont.monospacedSystemFont(ofSize: shortEdge * 0.020, weight: .regular)

                let titleStr = exif.lutName == "Original" ? "iPhone 15 Pro" : exif.lutName
                let subStr = "\(exif.focalLength)  •  \(exif.shutter)  •  ISO \(exif.iso)  •  \(exif.dateString)  •  © NDL"

                let titleAttrs: [NSAttributedString.Key: Any] = [
                    .font: titleFont,
                    .foregroundColor: primaryText
                ]
                let subAttrs: [NSAttributedString.Key: Any] = [
                    .font: subFont,
                    .foregroundColor: secondaryText
                ]

                let titleSize = (titleStr as NSString).size(withAttributes: titleAttrs)
                let subSize = (subStr as NSString).size(withAttributes: subAttrs)

                (titleStr as NSString).draw(
                    at: CGPoint(x: (canvasSize.width - titleSize.width) / 2, y: footerCenterY - titleSize.height * 0.9),
                    withAttributes: titleAttrs
                )
                (subStr as NSString).draw(
                    at: CGPoint(x: (canvasSize.width - subSize.width) / 2, y: footerCenterY + subSize.height * 0.35),
                    withAttributes: subAttrs
                )
            } else {
                // Leica / Hasselblad split footer: Left = Camera & LUT, Right = Red Dot + EXIF
                let titleFont = UIFont.systemFont(ofSize: shortEdge * 0.028, weight: .bold)
                let subFont = UIFont.systemFont(ofSize: shortEdge * 0.019, weight: .medium)
                let exifFont = UIFont.monospacedSystemFont(ofSize: shortEdge * 0.022, weight: .semibold)

                let leftTitle = "iPhone 15 Pro"
                let leftSub = "NDLPRO CAM  •  \(exif.lutName.uppercased())"

                let leftTitleAttrs: [NSAttributedString.Key: Any] = [.font: titleFont, .foregroundColor: primaryText]
                let leftSubAttrs: [NSAttributedString.Key: Any] = [.font: subFont, .foregroundColor: secondaryText]

                let ltSize = (leftTitle as NSString).size(withAttributes: leftTitleAttrs)
                let lsSize = (leftSub as NSString).size(withAttributes: leftSubAttrs)

                (leftTitle as NSString).draw(
                    at: CGPoint(x: sidePad, y: footerCenterY - ltSize.height * 0.95),
                    withAttributes: leftTitleAttrs
                )
                (leftSub as NSString).draw(
                    at: CGPoint(x: sidePad, y: footerCenterY + lsSize.height * 0.15),
                    withAttributes: leftSubAttrs
                )

                // Right side EXIF string + signature red dot
                let exifLine = "\(exif.focalLength)  \(exif.aperture)  \(exif.shutter)  ISO \(exif.iso)"
                let exifAttrs: [NSAttributedString.Key: Any] = [.font: exifFont, .foregroundColor: primaryText]
                let dateAttrs: [NSAttributedString.Key: Any] = [.font: subFont, .foregroundColor: secondaryText]

                let exifSize = (exifLine as NSString).size(withAttributes: exifAttrs)
                let dateLine = "\(exif.dateString)  •  © Nguyễn Đức Lương"
                let dateSize = (dateLine as NSString).size(withAttributes: dateAttrs)

                let rightEdge = canvasSize.width - sidePad
                (exifLine as NSString).draw(
                    at: CGPoint(x: rightEdge - exifSize.width, y: footerCenterY - exifSize.height * 0.95),
                    withAttributes: exifAttrs
                )
                (dateLine as NSString).draw(
                    at: CGPoint(x: rightEdge - dateSize.width, y: footerCenterY + dateSize.height * 0.15),
                    withAttributes: dateAttrs
                )

                // Signature Leica-style red accent dot separating left & right
                let dotSize = shortEdge * 0.022
                let dotX = rightEdge - max(exifSize.width, dateSize.width) - dotSize * 2.1
                let dotRect = CGRect(x: dotX, y: footerCenterY - dotSize / 2, width: dotSize, height: dotSize)
                UIColor(red: 0.89, green: 0.14, blue: 0.16, alpha: 1.0).setFill()
                cg.fillEllipse(in: dotRect)
            }
        }
    }
}
