import SwiftUI
import UIKit

struct RiceSceneView: View {
    @ScaledMetric(relativeTo: .body) private var typeScale: CGFloat = 1
    let node: RiceNode
    let theme: RiceManifest
    let images: [String: UIImage]

    var body: some View {
        scene
            .opacity(node.opacity ?? 1)
            .rotationEffect(.degrees(node.rotation ?? 0))
            .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var scene: some View {
        switch node.type {
        case "canvas":
            GeometryReader { geometry in
                ZStack {
                    ForEach(Array((node.children ?? []).enumerated()), id: \.offset) { _, child in
                        RiceSceneView(node: child, theme: theme, images: images)
                            .frame(width: geometry.size.width * (child.width ?? 0.8),
                                   height: geometry.size.height * (child.height ?? 0.2))
                            .position(x: geometry.size.width * (child.x ?? 0.5),
                                      y: geometry.size.height * (child.y ?? 0.5))
                    }
                }
            }
        case "stack":
            let children = Array((node.children ?? []).enumerated())
            if node.axis == "horizontal" {
                HStack(spacing: node.spacing ?? 4) {
                    ForEach(children, id: \.offset) { child in RiceSceneView(node: child.element, theme: theme, images: images) }
                }
            } else if node.axis == "overlay" {
                ZStack {
                    ForEach(children, id: \.offset) { child in RiceSceneView(node: child.element, theme: theme, images: images) }
                }
            } else {
                VStack(alignment: .leading, spacing: node.spacing ?? 4) {
                    ForEach(children, id: \.offset) { child in RiceSceneView(node: child.element, theme: theme, images: images) }
                }
            }
        case "text":
            if node.textAlignment == nil {
                Text(node.text ?? "")
                    .font(.system(size: (node.fontSize ?? 18) * typeScale, weight: fontWeight, design: fontDesign))
                    .foregroundStyle(color(node.token))
                    .lineLimit(3).minimumScaleFactor(0.7)
            } else {
                Text(node.text ?? "")
                    .font(.system(size: (node.fontSize ?? 18) * typeScale, weight: fontWeight, design: fontDesign))
                    .foregroundStyle(color(node.token))
                    .multilineTextAlignment(textAlignment)
                    .frame(maxWidth: .infinity, alignment: frameAlignment)
                    .lineLimit(3).minimumScaleFactor(0.7)
            }
        case "clock":
            if node.text == "time" {
                Text(Date.now, style: .time).font(.system(size: (node.fontSize ?? 32) * typeScale, weight: fontWeight, design: fontDesign)).foregroundStyle(color(node.token)).lineLimit(1).minimumScaleFactor(0.6)
            } else if node.text == "weekday" {
                Text(Date.now, format: .dateTime.weekday(.wide)).font(.system(size: (node.fontSize ?? 16) * typeScale, weight: fontWeight, design: fontDesign)).foregroundStyle(color(node.token)).lineLimit(1).minimumScaleFactor(0.6)
            } else {
                Text(Date.now, style: .date).font(.system(size: (node.fontSize ?? 16) * typeScale, weight: fontWeight, design: fontDesign)).foregroundStyle(color(node.token)).lineLimit(1).minimumScaleFactor(0.6)
            }
        case "symbol":
            Image(systemName: node.text ?? "star.fill")
                .font(.system(size: (node.fontSize ?? 40) * typeScale))
                .foregroundStyle(color(node.token))
                .accessibilityLabel(node.text?.replacingOccurrences(of: ".fill", with: "").replacingOccurrences(of: ".", with: " ") ?? "Symbol")
        case "shape":
            RoundedRectangle(cornerRadius: node.radius ?? 8).fill(color(node.token)).frame(minHeight: 12)
                .overlay { RoundedRectangle(cornerRadius: node.radius ?? 8).strokeBorder(color(node.borderToken ?? "foreground"), lineWidth: node.borderWidth ?? 0) }
        case "gradient":
            LinearGradient(colors: [color(node.token), color(node.gradientEndToken ?? "background")],
                           startPoint: gradientPoints.0, endPoint: gradientPoints.1)
                .clipShape(RoundedRectangle(cornerRadius: node.radius ?? 0))
                .overlay { RoundedRectangle(cornerRadius: node.radius ?? 0).strokeBorder(color(node.borderToken ?? "foreground"), lineWidth: node.borderWidth ?? 0) }
        case "image":
            if let assetID = node.asset, let image = images[assetID] {
                RicePhotoView(node: node, image: image, borderColor: color(node.borderToken ?? "foreground"))
            } else {
                Image(systemName: "photo").foregroundStyle(color("accent"))
            }
        case "spacer": Spacer(minLength: node.spacing ?? 4)
        default: EmptyView()
        }
    }

    private func color(_ key: String?) -> Color {
        Color(hex: theme.tokens[key ?? "foreground"] ?? "#FFFFFF") ?? .white
    }

    private var fontDesign: Font.Design {
        switch node.fontDesign {
        case "rounded": .rounded
        case "serif": .serif
        case "monospaced": .monospaced
        default: node.type == "clock" && node.text == "time" ? .rounded : .default
        }
    }

    private var fontWeight: Font.Weight {
        switch node.fontWeight {
        case "regular": .regular
        case "semibold": .semibold
        case "bold": .bold
        case "heavy": .heavy
        case "medium": .medium
        default: node.type == "clock" ? (node.text == "time" ? .semibold : .regular) : .medium
        }
    }

    private var gradientPoints: (UnitPoint, UnitPoint) {
        switch node.gradientDirection {
        case "horizontal": (.leading, .trailing)
        case "vertical": (.top, .bottom)
        default: (.topLeading, .bottomTrailing)
        }
    }

    private var textAlignment: TextAlignment {
        switch node.textAlignment {
        case "center": .center
        case "trailing": .trailing
        default: .leading
        }
    }

    private var frameAlignment: Alignment {
        switch node.textAlignment {
        case "center": .center
        case "trailing": .trailing
        default: .leading
        }
    }
}

private struct RicePhotoView: View {
    let node: RiceNode
    let image: UIImage
    let borderColor: Color

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let bounds = node.imageShape == "circle" ? CGSize(width: side, height: side) : geometry.size
            let radius = node.imageShape == "circle" ? side / 2 : (node.imageShape == "rounded" ? (node.radius ?? 16) : 0)
            let rect = RiceImages.imageRect(imageSize: image.size, bounds: bounds, fit: node.imageFit == "fit",
                                           zoom: node.imageScale ?? 1, focalX: node.focalX ?? 0.5, focalY: node.focalY ?? 0.5)
            ZStack {
                Image(uiImage: image).resizable()
                    .frame(width: rect.width, height: rect.height)
                    .position(x: rect.midX, y: rect.midY)
            }
            .frame(width: bounds.width, height: bounds.height)
            .clipShape(RoundedRectangle(cornerRadius: radius))
            .overlay { RoundedRectangle(cornerRadius: radius).strokeBorder(borderColor, lineWidth: node.borderWidth ?? 0) }
            .frame(width: geometry.size.width, height: geometry.size.height)
        }
        .accessibilityLabel("Photo")
    }
}

struct RiceComponentView: View {
    let component: RiceComponent
    let theme: RiceManifest
    let images: [String: UIImage]

    var body: some View {
        RiceSceneView(node: component.root, theme: theme, images: images)
            .padding(component.root.type == "canvas" ? 0 : 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(Color(hex: theme.tokens[component.background ?? "background"] ?? "#000000") ?? .black)
            .clipShape(RoundedRectangle(cornerRadius: 22))
    }
}
