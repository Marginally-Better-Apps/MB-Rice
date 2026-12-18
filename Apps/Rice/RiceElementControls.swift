import SwiftUI

struct RiceElementControls: View {
    @ObservedObject var model: RiceAppModel
    let componentID: String
    let index: Int
    let onReplacePhoto: () -> Void
    let onSelect: (Int?) -> Void

    private var node: RiceNode? {
        guard let children = model.draftTheme.components.first(where: { $0.id == componentID })?.root.children,
              children.indices.contains(index) else { return nil }
        return children[index]
    }

    var body: some View {
        if let node {
            Section("Selected \(node.type == "image" ? "photo" : node.type)") {
                contentControls(node)
                if ["text", "clock", "symbol"].contains(node.type) {
                    tokenPicker("Color", key: \.token, fallback: "foreground")
                    numberSlider(node.type == "symbol" ? "Symbol size" : "Text size", key: \.fontSize, fallback: 20, range: 8...120)
                }
                if node.type == "shape" || node.type == "gradient" {
                    tokenPicker(node.type == "gradient" ? "Start color" : "Color", key: \.token, fallback: "accent")
                    if node.type == "gradient" {
                        tokenPicker("End color", key: \.gradientEndToken, fallback: "background")
                        Picker("Direction", selection: string(\.gradientDirection, fallback: "diagonal")) {
                            Text("Diagonal").tag("diagonal")
                            Text("Horizontal").tag("horizontal")
                            Text("Vertical").tag("vertical")
                        }
                    }
                    numberSlider("Corner roundness", key: \.radius, fallback: node.type == "shape" ? 8 : 0, range: 0...100)
                }
            }
            if node.type == "image" {
                Section("Photo styling") {
                    Picker("Frame", selection: string(\.imageShape, fallback: "rectangle")) {
                        Text("Rectangle").tag("rectangle")
                        Text("Rounded").tag("rounded")
                        Text("Circle").tag("circle")
                    }
                    if node.imageShape == "rounded" {
                        numberSlider("Corner roundness", key: \.radius, fallback: 16, range: 0...100)
                    }
                    Picker("Photo fit", selection: string(\.imageFit, fallback: "fill")) {
                        Text("Fill frame").tag("fill")
                        Text("Show whole photo").tag("fit")
                    }
                    if node.imageFit != "fit" {
                        numberSlider("Zoom", key: \.imageScale, fallback: 1, range: 1...4, suffix: "×")
                        numberSlider("Crop horizontally", key: \.focalX, fallback: 0.5, range: 0...1, percent: true)
                        numberSlider("Crop vertically", key: \.focalY, fallback: 0.5, range: 0...1, percent: true)
                        Button("Reset crop") {
                            model.editNode(componentID: componentID, path: [index]) {
                                $0.imageScale = 1; $0.focalX = 0.5; $0.focalY = 0.5
                            }
                        }
                    }
                    Button("Use as widget background", systemImage: "photo.fill") {
                        model.usePhotoAsBackground(componentID: componentID, index: index)
                        onSelect(0)
                    }
                }
            }
            Section {
                DisclosureGroup("Size and position") {
                    numberSlider("Width", key: \.width, fallback: 0.8, range: 0.05...1, percent: true)
                    numberSlider("Height", key: \.height, fallback: 0.2, range: 0.05...1, percent: true)
                    numberSlider("Horizontal position", key: \.x, fallback: 0.5, range: 0...1, percent: true)
                    numberSlider("Vertical position", key: \.y, fallback: 0.5, range: 0...1, percent: true)
                    numberSlider("Rotation", key: \.rotation, fallback: 0, range: -180...180, suffix: "°")
                    Button("Center element", systemImage: "scope") {
                        model.editNode(componentID: componentID, path: [index]) { $0.x = 0.5; $0.y = 0.5 }
                    }
                }
            }
            Section {
                DisclosureGroup("Appearance") {
                    if ["text", "clock"].contains(node.type) {
                        Picker("Font", selection: string(\.fontDesign, fallback: node.type == "clock" && node.text == "time" ? "rounded" : "default")) {
                            Text("Default").tag("default")
                            Text("Rounded").tag("rounded")
                            Text("Serif").tag("serif")
                            Text("Monospaced").tag("monospaced")
                        }
                        Picker("Weight", selection: string(\.fontWeight, fallback: node.type == "clock" ? (node.text == "time" ? "semibold" : "regular") : "medium")) {
                            Text("Regular").tag("regular")
                            Text("Medium").tag("medium")
                            Text("Semibold").tag("semibold")
                            Text("Bold").tag("bold")
                            Text("Heavy").tag("heavy")
                        }
                    }
                    if node.type == "text" {
                        Picker("Alignment", selection: string(\.textAlignment, fallback: "leading")) {
                            Text("Left").tag("leading")
                            Text("Center").tag("center")
                            Text("Right").tag("trailing")
                        }
                    }
                    numberSlider("Opacity", key: \.opacity, fallback: 1, range: 0...1, percent: true)
                    if ["image", "shape", "gradient"].contains(node.type) {
                        numberSlider("Border width", key: \.borderWidth, fallback: 0, range: 0...12)
                        if (node.borderWidth ?? 0) > 0 {
                            tokenPicker("Border color", key: \.borderToken, fallback: "foreground")
                        }
                    }
                }
            }
            Section("Layer actions") {
                Button("Duplicate element", systemImage: "plus.square.on.square") {
                    if let copy = model.duplicateElement(componentID: componentID, index: index) { onSelect(copy) }
                }
                Button("Bring forward", systemImage: "square.3.layers.3d.top.filled") {
                    model.reorderElement(componentID: componentID, index: index, direction: 1)
                    onSelect(index + 1)
                }
                .disabled(index >= (model.draftTheme.components.first(where: { $0.id == componentID })?.root.children?.count ?? 0) - 1)
                Button("Send backward", systemImage: "square.3.layers.3d.bottom.filled") {
                    model.reorderElement(componentID: componentID, index: index, direction: -1)
                    onSelect(index - 1)
                }
                .disabled(index == 0)
                Button("Remove element", role: .destructive) {
                    model.removeElement(componentID: componentID, index: index)
                    onSelect(nil)
                }
            }
        }
    }

    @ViewBuilder private func contentControls(_ node: RiceNode) -> some View {
        switch node.type {
        case "text":
            TextField("Text", text: Binding(get: { self.node?.text ?? "" }, set: { value in
                model.editNode(componentID: componentID, path: [index]) { $0.text = String(value.prefix(500)) }
            }), axis: .vertical)
            .lineLimit(1...4)
        case "clock":
            Picker("Show", selection: string(\.text, fallback: "time")) {
                Text("Time").tag("time")
                Text("Date").tag("date")
                Text("Weekday").tag("weekday")
            }
        case "symbol":
            Picker("Symbol", selection: string(\.text, fallback: "star.fill")) {
                ForEach(RiceValidator.symbols, id: \.self) { symbol in
                    Label(symbol.replacingOccurrences(of: ".fill", with: "").replacingOccurrences(of: ".", with: " ").capitalized, systemImage: symbol).tag(symbol)
                }
            }
        case "image":
            Button("Replace photo", systemImage: "photo.on.rectangle", action: onReplacePhoto)
        default: EmptyView()
        }
    }

    private func string(_ key: WritableKeyPath<RiceNode, String?>, fallback: String) -> Binding<String> {
        Binding(get: { node?[keyPath: key] ?? fallback }, set: { value in
            model.editNode(componentID: componentID, path: [index]) { $0[keyPath: key] = value }
        })
    }

    private func tokenPicker(_ title: String, key: WritableKeyPath<RiceNode, String?>, fallback: String) -> some View {
        Picker(title, selection: string(key, fallback: fallback)) {
            ForEach(model.draftTheme.tokens.keys.sorted(), id: \.self) { key in Text(key.capitalized).tag(key) }
        }
    }

    private func numberSlider(_ title: String, key: WritableKeyPath<RiceNode, Double?>, fallback: Double,
                              range: ClosedRange<Double>, percent: Bool = false, suffix: String = "") -> some View {
        let value = node?[keyPath: key] ?? fallback
        let formatted = suffix == "×" ? String(format: "%.1f", value) : String(Int((percent ? value * 100 : value).rounded()))
        return VStack(alignment: .leading, spacing: 6) {
            LabeledContent(title, value: formatted + (percent ? "%" : suffix))
            Slider(value: Binding(get: { node?[keyPath: key] ?? fallback }, set: { value in
                model.editNode(componentID: componentID, path: [index]) { $0[keyPath: key] = value }
            }), in: range)
            .accessibilityLabel(title)
        }
    }
}
