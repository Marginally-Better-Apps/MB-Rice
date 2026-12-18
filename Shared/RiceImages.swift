import Foundation
import ImageIO
import UIKit

enum RiceImages {
    /// The same crop geometry is used by the editor and WidgetKit renderer.
    static func imageRect(imageSize: CGSize, bounds: CGSize, fit: Bool, zoom: Double,
                          focalX: Double, focalY: Double) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0 else { return .zero }
        let horizontal = bounds.width / imageSize.width
        let vertical = bounds.height / imageSize.height
        let scale = (fit ? min(horizontal, vertical) : max(horizontal, vertical)) * (fit ? 1 : zoom)
        let width = imageSize.width * scale
        let height = imageSize.height * scale
        return CGRect(x: width > bounds.width ? -(width - bounds.width) * focalX : (bounds.width - width) / 2,
                      y: height > bounds.height ? -(height - bounds.height) * focalY : (bounds.height - height) / 2,
                      width: width, height: height)
    }

    static func referencedIDs(in node: RiceNode) -> Set<String> {
        var ids: Set<String> = []
        if let asset = node.asset { ids.insert(asset) }
        for child in node.children ?? [] { ids.formUnion(referencedIDs(in: child)) }
        return ids
    }

    static func load(component: RiceComponent, theme: RiceManifest, data: (RiceAsset) -> Data?) -> [String: UIImage] {
        let ids = referencedIDs(in: component.root)
        var result: [String: UIImage] = [:]
        for asset in theme.assets where ids.contains(asset.id) {
            guard let bytes = data(asset), let source = CGImageSourceCreateWithData(bytes as CFData, nil) else { continue }
            let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                           kCGImageSourceThumbnailMaxPixelSize: 768,
                                           kCGImageSourceCreateThumbnailWithTransform: true]
            if let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) {
                result[asset.id] = UIImage(cgImage: image)
            }
        }
        return result
    }
}
