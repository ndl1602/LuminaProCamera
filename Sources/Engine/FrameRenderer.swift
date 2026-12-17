import UIKit

/// Renders signature camera border frames (Leica W, Leica B, Polaroid, 35mm Film)
/// AND optional glowing retro 90s orange film date stamp (`'26 12 16` Contax T2 / Dazz Cam style).
enum FrameRenderer {
    /// Burns a glowing vintage 90s orange film camera date stamp directly onto the lower-right corner of a photo.
    static func applyFilmDateStamp(to image: UIImage, date: Date = Date()) -> UIImage {
        let imgW = image.size.width
        let imgH = image.size.height
        let shortEdge = min(imgW, imgH)

        let formatter = DateFormatter()
        formatter.dateFormat = "''yy  MM  dd"
        let stampText = formatter.string(from: date)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: image.size, format: format)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            image.draw(in: CGRect(origin: .zero, size: image.size))

            let fontSize = shortEdge * 0.036
            let font = UIFont.monospacedDigitSystemFont(ofSize: fontSize, weight: .bold)

            // Authentic glowing orange-amber phosphor halo (like Contax T2 / Yashica T4 Quartz Date)
            let glowShadow = NSShadow()
            glowShadow.shadowColor = UIColor(red: 1.0, green: 0.32, blue: 0.02, alpha: 0.92)
            glowShadow.shadowBlurRadius = shortEdge * 0.012
            glowShadow.shadowOffset = .zero

            let attrs: [NSAttributedString.Key: Any] = [
                .font: font,
                .foregroundColor: UIColor(red: 1.0, green: 0.62, blue: 0.14, alpha: 0.94),
                .shadow: glowShadow,
                .kern: fontSize * 0.08
            ]

            let size = (stampText as NSString).size(withAttributes: attrs)
            let marginX = shortEdge * 0.055
            let marginY = shortEdge * 0.048
            let pt = CGPoint(x: imgW - size.width - marginX, y: imgH - size.height - marginY)

            // Double-pass draw for richer optical light bleed
            cg.saveGState()
            (stampText as NSString).draw(at: pt, withAttributes: attrs)
            (stampText as NSString).draw(at: pt, withAttributes: attrs)
            cg.restoreGState()
        }
    }

    static func apply(frame: FrameStyle, to image: UIImage, exif: PhotoExifMetadata) -> UIImage {
        guard frame != .none else { return image }

        let imgW = image.size.width
        let imgH = image.size.height
        let shortEdge = min(imgW, imgH)

        if frame == .film35mm {
            return applyFilm35mmFrame(to: image, exif: exif, shortEdge: shortEdge)
        }

        let sidePad: CGFloat
        let topPad: CGFloat
        let bottomPad: CGFloat
        let bgColor: UIColor
        let primaryText: UIColor
        let secondaryText: UIColor

        switch frame {
        case .none, .film35mm:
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

            let photoRect = CGRect(x: sidePad, y: topPad, width: imgW, height: imgH)
            image.draw(in: photoRect)

            if frame == .polaroid {
                UIColor(white: 0.85, alpha: 1.0).setStroke()
                cg.setLineWidth(max(1.0, shortEdge * 0.0015))
                cg.stroke(photoRect)
            }

            let footerTop = topPad + imgH
            let footerCenterY = footerTop + bottomPad * 0.5

            if frame == .polaroid {
                let titleFont = UIFont.systemFont(ofSize: shortEdge * 0.034, weight: .semibold)
                let subFont = UIFont.monospacedSystemFont(ofSize: shortEdge * 0.020, weight: .regular)

                let titleStr = exif.lutName == "Original" ? "iPhone 15 Pro" : exif.lutName
                let subStr = "\(exif.focalLength)  •  \(exif.aperture)  •  \(exif.shutter)  •  ISO \(exif.iso)  •  © NDL"

                let titleAttrs: [NSAttributedString.Key: Any] = [.font: titleFont, .foregroundColor: primaryText]
                let subAttrs: [NSAttributedString.Key: Any] = [.font: subFont, .foregroundColor: secondaryText]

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

                let exifLine = "\(exif.focalLength)  \(exif.aperture)  \(exif.shutter)  ISO \(exif.iso)"
                let exifAttrs: [NSAttributedString.Key: Any] = [.font: exifFont, .foregroundColor: primaryText]
                let dateAttrs: [NSAttributedString.Key: Any] = [.font: subFont, .foregroundColor: secondaryText]

                let exifSize = (exifLine as NSString).size(withAttributes: exifAttrs)
                let customAuthor = (UserDefaults.standard.string(forKey: "NDLProCam.CustomAuthorName") ?? "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let authorLabel = customAuthor.isEmpty ? "Nguyễn Đức Lương" : customAuthor
                let dateLine = "\(exif.dateString)  •  © \(authorLabel)"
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

                let dotSize = shortEdge * 0.022
                let dotX = rightEdge - max(exifSize.width, dateSize.width) - dotSize * 2.1
                let dotRect = CGRect(x: dotX, y: footerCenterY - dotSize / 2, width: dotSize, height: dotSize)
                UIColor(red: 0.89, green: 0.14, blue: 0.16, alpha: 1.0).setFill()
                cg.fillEllipse(in: dotRect)
            }
        }
    }

    // MARK: - Classic 35mm Film Rebate Frame (Kodak / NDL Sprocket Marks & Amber Rebate Text)

    private static func applyFilm35mmFrame(to image: UIImage, exif: PhotoExifMetadata, shortEdge: CGFloat) -> UIImage {
        let imgW = image.size.width
        let imgH = image.size.height
        let sideMargin = shortEdge * 0.095
        let vertMargin = shortEdge * 0.048
        let canvasSize = CGSize(width: imgW + sideMargin * 2, height: imgH + vertMargin * 2)

        let format = UIGraphicsImageRendererFormat()
        format.scale = 1.0
        format.opaque = true

        let renderer = UIGraphicsImageRenderer(size: canvasSize, format: format)
        return renderer.image { ctx in
            let cg = ctx.cgContext
            // Deep film-rebate black
            UIColor(red: 0.04, green: 0.04, blue: 0.045, alpha: 1.0).setFill()
            cg.fill(CGRect(origin: .zero, size: canvasSize))

            // Draw photo
            let photoRect = CGRect(x: sideMargin, y: vertMargin, width: imgW, height: imgH)
            image.draw(in: photoRect)

            // Draw classic 35mm sprocket holes along left and right film borders
            let holeW = sideMargin * 0.44
            let holeH = holeW * 1.45
            let holeSpacing = holeH * 1.65
            let holeCorner = holeW * 0.22
            let leftHoleX = (sideMargin - holeW) * 0.42
            let rightHoleX = canvasSize.width - sideMargin + (sideMargin - holeW) * 0.58

            UIColor(white: 0.92, alpha: 0.88).setFill()
            var y = vertMargin * 0.8
            while y + holeH < canvasSize.height - vertMargin * 0.5 {
                let leftPath = UIBezierPath(roundedRect: CGRect(x: leftHoleX, y: y, width: holeW, height: holeH), cornerRadius: holeCorner)
                let rightPath = UIBezierPath(roundedRect: CGRect(x: rightHoleX, y: y, width: holeW, height: holeH), cornerRadius: holeCorner)
                leftPath.fill()
                rightPath.fill()
                y += holeSpacing
            }

            // Amber film edge markings top & bottom
            let amberColor = UIColor(red: 0.96, green: 0.65, blue: 0.22, alpha: 0.92)
            let edgeFont = UIFont.monospacedSystemFont(ofSize: vertMargin * 0.44, weight: .bold)
            let edgeAttrs: [NSAttributedString.Key: Any] = [.font: edgeFont, .foregroundColor: amberColor]

            let topMark = "NDLPRO 400   •   \(exif.lutName.uppercased())   •   36A"
            let bottomMark = "\(exif.focalLength)  \(exif.aperture)  \(exif.shutter)  ISO \(exif.iso)   •   © NGUYỄN ĐỨC LƯƠNG"

            let topSize = (topMark as NSString).size(withAttributes: edgeAttrs)
            let botSize = (bottomMark as NSString).size(withAttributes: edgeAttrs)

            (topMark as NSString).draw(
                at: CGPoint(x: (canvasSize.width - topSize.width) / 2, y: (vertMargin - topSize.height) / 2),
                withAttributes: edgeAttrs
            )
            (bottomMark as NSString).draw(
                at: CGPoint(x: (canvasSize.width - botSize.width) / 2, y: canvasSize.height - vertMargin + (vertMargin - botSize.height) / 2),
                withAttributes: edgeAttrs
            )
        }
    }
}
