import XCTest
import SwiftUI
import UIKit
@testable import Rice

final class RiceTests: XCTestCase {
    func testPresetsValidateAndRoundTrip() throws {
        for theme in RicePresets.all {
            try RiceValidator.validate(theme)
            let bytes = try RicePack.builtIn(theme).archive()
            let imported = try RicePack.read(bytes)
            XCTAssertEqual(imported.manifest, theme)
        }
    }

    func testRejectsUnknownCapabilityAndScriptNode() throws {
        var theme = RicePresets.all[0]
        theme.requires = ["run-script"]
        XCTAssertThrowsError(try RiceValidator.validate(theme))
        theme.requires = []
        theme.components[0].root.children?[0].type = "script"
        XCTAssertThrowsError(try RiceValidator.validate(theme))
    }

    func testRejectsDuplicateJSONKey() throws {
        let data = Data(#"{"id":"one","id":"two"}"#.utf8)
        XCTAssertThrowsError(try StrictJSON.checkDuplicateKeys(data))
    }

    func testRejectsTruncatedArchiveAndInvalidPath() throws {
        XCTAssertThrowsError(try RicePack.read(Data([1, 2, 3])))
        XCTAssertFalse(RiceValidator.safePath("assets/../secret"))
        XCTAssertFalse(RiceValidator.safePath("/absolute"))
        XCTAssertFalse(RiceValidator.safePath("assets\\bad"))
    }

    func testAtomicStoreRoundTrip() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = RiceStore(root: root)
        var state = try store.read()
        state.activeThemeID = "dusk"
        try store.write(state)
        XCTAssertEqual(try store.read().activeThemeID, "dusk")
    }

    func testImportedThemeCommitsAfterFiles() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = RiceStore(root: root)
        var theme = RicePresets.all[0]
        theme.id = "imported-paper"
        let pack = RicePack.builtIn(theme)
        try store.install(pack.manifest, files: pack.files)
        XCTAssertTrue(try store.read().themes.contains(where: { $0.id == theme.id }))
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.assetURL(themeID: theme.id, path: theme.license).path))
        XCTAssertThrowsError(try store.install(pack.manifest, files: pack.files))
    }

    func testSavedCanvasThemeCanBeLoadedWithItsArtwork() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = RiceStore(root: root)
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "valid-image", withExtension: "ricepack"))
        let imported = try RicePack.read(Data(contentsOf: url))
        try store.install(imported.manifest, files: imported.files)

        var saved = imported.manifest
        saved.id = "custom-saved-image"
        var image = RiceNode(type: "image", asset: saved.assets[0].id, x: 0.3, y: 0.7, width: 0.5, height: 0.4)
        image.radius = 0
        saved.components[0].root = RiceNode(type: "canvas", children: [image])
        let files = try store.files(for: imported.manifest)
        try store.install(saved, files: files)

        let loaded = try XCTUnwrap(store.read().themes.first(where: { $0.id == saved.id }))
        XCTAssertEqual(loaded.components[0].root.children?[0].x, 0.3)
        XCTAssertEqual(try store.files(for: loaded)[saved.assets[0].path], files[saved.assets[0].path])
    }

    func testLocalThemesMigrateToSharedStorageWithArtwork() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let local = RiceStore(root: root.appending(path: "local"))
        let shared = RiceStore(root: root.appending(path: "shared"))
        let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "valid-image", withExtension: "ricepack"))
        let pack = try RicePack.read(Data(contentsOf: url))
        try local.install(pack.manifest, files: pack.files)
        var state = try local.read()
        state.activeThemeID = pack.manifest.id
        try local.write(state)

        XCTAssertTrue(try shared.migrateIfEmpty(from: local))
        XCTAssertEqual(try shared.read().activeThemeID, pack.manifest.id)
        XCTAssertEqual(try shared.files(for: pack.manifest)[pack.manifest.assets[0].path], pack.files[pack.manifest.assets[0].path])
        XCTAssertFalse(try shared.migrateIfEmpty(from: local))
    }

    func testNewSharedStoreGetsInitialTheme() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = RiceStore(root: root)
        XCTAssertFalse(store.hasSavedState)
        try store.initializeIfNeeded()
        XCTAssertTrue(store.hasSavedState)
        XCTAssertEqual(try store.read().activeThemeID, RicePresets.all[0].id)
        var changed = try store.read()
        changed.activeThemeID = RicePresets.all[1].id
        try store.write(changed)
        try store.initializeIfNeeded()
        XCTAssertEqual(try store.read().activeThemeID, RicePresets.all[1].id)
    }

    func testWidgetReadsActivatedSlotFromSharedState() throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = RiceStore(root: root)
        var state = RiceStore.initialState()
        let chosen = RicePresets.all[1]
        state.activeThemeID = chosen.id
        state.slots[0].themeID = chosen.id
        state.slots[0].componentID = chosen.slots[0].component
        try store.write(state)

        let readStart = Date.now
        let content = try store.widgetContent(slotID: "main-clock")
        XCTAssertEqual(content.theme.id, chosen.id)
        XCTAssertEqual(content.component.id, chosen.slots[0].component)
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(store.lastWidgetRead()), readStart)
        XCTAssertThrowsError(try store.widgetContent(slotID: "unknown"))
    }

    func testSymbolStyleRoundTripAndRejectsInvalidValues() throws {
        var theme = RicePresets.all[0]
        theme.components[0].root = RiceNode(type: "canvas", children: [
            RiceNode(type: "symbol", text: "star.fill", token: "accent", fontSize: 42, opacity: 0.65, x: 0.5, y: 0.5, width: 0.3, height: 0.3),
            RiceNode(type: "text", text: "A note", fontDesign: "serif", textAlignment: "center")
        ])
        try RiceValidator.validate(theme)
        XCTAssertEqual(try RicePack.read(RicePack.builtIn(theme).archive()).manifest, theme)
        theme.components[0].root.children?[0].text = "not.a.real.symbol"
        XCTAssertThrowsError(try RiceValidator.validate(theme))
        theme.components[0].root.children?[0].text = "star.fill"
        theme.components[0].root.children?[0].opacity = 1.5
        XCTAssertThrowsError(try RiceValidator.validate(theme))
    }

    func testCanvasRejectsOffscreenPosition() throws {
        var theme = RicePresets.all[0]
        theme.components[0].root = RiceNode(type: "canvas", children: [
            RiceNode(type: "text", text: "Hello", x: 1.2, y: 0.5, width: 0.5, height: 0.2)
        ])
        XCTAssertThrowsError(try RiceValidator.validate(theme))
    }

    func testPhotoCropGeometryKeepsEdgesInFrameAndFitsWholeImage() {
        let image = CGSize(width: 400, height: 200)
        let bounds = CGSize(width: 100, height: 100)
        XCTAssertEqual(RiceImages.imageRect(imageSize: image, bounds: bounds, fit: false, zoom: 1, focalX: 0, focalY: 0.5),
                       CGRect(x: 0, y: 0, width: 200, height: 100))
        XCTAssertEqual(RiceImages.imageRect(imageSize: image, bounds: bounds, fit: false, zoom: 1, focalX: 1, focalY: 0.5),
                       CGRect(x: -100, y: 0, width: 200, height: 100))
        XCTAssertEqual(RiceImages.imageRect(imageSize: image, bounds: bounds, fit: false, zoom: 2, focalX: 0.5, focalY: 1),
                       CGRect(x: -150, y: -100, width: 400, height: 200))
        XCTAssertEqual(RiceImages.imageRect(imageSize: image, bounds: bounds, fit: true, zoom: 4, focalX: 1, focalY: 1),
                       CGRect(x: 0, y: 25, width: 100, height: 50))
    }

    func testNewStylesRoundTripAndRejectUnsafeValues() throws {
        var theme = RicePresets.all[0]
        var node = RiceNode(type: "gradient", token: "accent", radius: 24, x: 0.5, y: 0.5, width: 0.8, height: 0.8)
        node.rotation = -35
        node.fontWeight = "heavy"
        node.imageFit = "fill"
        node.imageShape = "circle"
        node.imageScale = 2.5
        node.focalX = 0.1
        node.focalY = 0.9
        node.borderWidth = 4
        node.borderToken = "foreground"
        node.gradientEndToken = "secondary"
        node.gradientDirection = "horizontal"
        theme.components[0].root = RiceNode(type: "canvas", children: [node])
        XCTAssertEqual(try RicePack.read(RicePack.builtIn(theme).archive()).manifest, theme)
        let invalidNumbers: [(WritableKeyPath<RiceNode, Double?>, Double)] = [
            (\.rotation, 181), (\.rotation, .infinity), (\.imageScale, 0.5), (\.imageScale, 4.1),
            (\.focalX, -0.1), (\.focalY, 1.1), (\.borderWidth, 13), (\.borderWidth, .nan)
        ]
        for (key, value) in invalidNumbers {
            var invalid = theme
            invalid.components[0].root.children?[0][keyPath: key] = value
            XCTAssertThrowsError(try RiceValidator.validate(invalid))
        }
        let invalidStrings: [(WritableKeyPath<RiceNode, String?>, String)] = [
            (\.imageShape, "triangle"), (\.imageFit, "stretch"), (\.fontWeight, "unknown"),
            (\.borderToken, "missing-color"), (\.gradientEndToken, "missing-color"), (\.gradientDirection, "random")
        ]
        for (key, value) in invalidStrings {
            var invalid = theme
            invalid.components[0].root.children?[0][keyPath: key] = value
            XCTAssertThrowsError(try RiceValidator.validate(invalid))
        }
    }

    @MainActor func testPhotoReplacementPreservesFrameAndExportsOnlyUsedPhotos() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let store = RiceStore(root: root)
        let model = RiceAppModel(store: store)
        let componentID = model.draftTheme.components[0].id
        model.makeCanvas(componentID: componentID)
        let photo = try XCTUnwrap(testPhoto().pngData())
        let addedIndex = await model.addWidgetPhoto(photo, componentID: componentID)
        let index = try XCTUnwrap(addedIndex)
        let oldAsset = try XCTUnwrap(model.draftTheme.components[0].root.children?[index].asset)
        model.editNode(componentID: componentID, path: [index]) {
            $0.imageShape = "circle"; $0.rotation = 25; $0.borderWidth = 3; $0.borderToken = "accent"
            $0.imageScale = 2; $0.focalX = 0.2
        }
        let replacement = await model.addWidgetPhoto(photo, componentID: componentID, replacing: index)
        XCTAssertEqual(replacement, index)
        let node = try XCTUnwrap(model.draftTheme.components[0].root.children?[index])
        XCTAssertNotEqual(node.asset, oldAsset)
        XCTAssertEqual(node.imageShape, "circle")
        XCTAssertEqual(node.rotation, 25)
        XCTAssertEqual(node.borderWidth, 3)
        XCTAssertEqual(node.imageScale, 1)
        XCTAssertEqual(node.focalX, 0.5)
        model.saveDraft(name: "Photo collage")
        XCTAssertNil(model.error)
        let saved = try XCTUnwrap(store.read().themes.first(where: { $0.id == model.draftTheme.id }))
        XCTAssertEqual(saved.assets.count, 1)
        XCTAssertFalse(saved.assets.contains { $0.id == oldAsset })
        let files = try store.files(for: saved)
        let pack = try RicePack.read(RicePack(manifest: saved, files: files).archive())
        XCTAssertEqual(pack.manifest.components[0].root.children?[index], node)
        XCTAssertNotNil(pack.files[saved.assets[0].path])
        model.loadDraft(saved.id)
        XCTAssertNotNil(model.previewImages[componentID]?[try XCTUnwrap(node.asset)])
    }

    @MainActor func testDuplicateUndoAndBackgroundPlacementPreservePhotoStyle() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let model = RiceAppModel(store: RiceStore(root: root))
        let componentID = model.draftTheme.components[0].id
        model.makeCanvas(componentID: componentID)
        let addedIndex = await model.addWidgetPhoto(try XCTUnwrap(testPhoto().pngData()), componentID: componentID)
        let index = try XCTUnwrap(addedIndex)
        model.editNode(componentID: componentID, path: [index]) { $0.rotation = -15; $0.imageScale = 2 }
        let original = model.draftTheme
        let copyIndex = try XCTUnwrap(model.duplicateElement(componentID: componentID, index: index))
        let nodes = try XCTUnwrap(model.draftTheme.components[0].root.children)
        XCTAssertEqual(nodes[copyIndex].asset, nodes[index].asset)
        XCTAssertEqual(nodes[copyIndex].rotation, -15)
        XCTAssertEqual(nodes[copyIndex].imageScale, 2)
        model.undo()
        XCTAssertEqual(model.draftTheme, original)
        model.redo()
        model.usePhotoAsBackground(componentID: componentID, index: copyIndex)
        let background = try XCTUnwrap(model.draftTheme.components[0].root.children?.first)
        XCTAssertEqual(background.type, "image")
        XCTAssertEqual(background.width, 1)
        XCTAssertEqual(background.height, 1)
        XCTAssertEqual(background.x, 0.5)
        XCTAssertEqual(background.imageShape, "rectangle")
        XCTAssertEqual(background.rotation, 0)
        XCTAssertEqual(background.imageScale, 2)
    }

    @MainActor func testElementLimitDoesNotChangeDraftOrSelectMissingCopy() async throws {
        let root = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        let model = RiceAppModel(store: RiceStore(root: root))
        let componentID = model.draftTheme.components[0].id
        model.draftTheme.components[0].root = RiceNode(type: "canvas", children: (0..<32).map { _ in RiceNode(type: "text", text: "Layer") })
        let original = model.draftTheme
        XCTAssertNil(model.duplicateElement(componentID: componentID, index: 0))
        XCTAssertEqual(model.draftTheme, original)
        let photoIndex = await model.addWidgetPhoto(try XCTUnwrap(testPhoto().pngData()), componentID: componentID)
        XCTAssertNil(photoIndex)
        XCTAssertEqual(model.draftTheme, original)
    }

    @MainActor func testPhotoRendererUsesCropAndCircleMaskAndFullCanvas() throws {
        let photo = testPhoto()
        var node = RiceNode(type: "image", asset: "test", x: 0.5, y: 0.5, width: 1, height: 1)
        node.focalX = 0
        var component = RicePresets.all[0].components[0]
        component.root = RiceNode(type: "canvas", children: [node])
        var theme = RicePresets.all[0]
        theme.tokens["background"] = "#000000"
        let leftCrop = try renderPixels(RiceComponentView(component: component, theme: theme, images: ["test": photo]))
        // A full-canvas photo reaches beyond the old 16-point inset.
        XCTAssertGreaterThan(leftCrop(8, 50).0, 200)
        node.focalX = 1
        node.imageShape = "circle"
        component.root.children = [node]
        let circle = try renderPixels(RiceComponentView(component: component, theme: theme, images: ["test": photo]))
        XCTAssertGreaterThan(circle(92, 50).2, 200)
        XCTAssertLessThan(circle(8, 8).2, 200)
    }

    @MainActor private func testPhoto() -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 300, height: 100), format: format).image { context in
            UIColor.red.setFill(); context.fill(CGRect(x: 0, y: 0, width: 100, height: 100))
            UIColor.green.setFill(); context.fill(CGRect(x: 100, y: 0, width: 100, height: 100))
            UIColor.blue.setFill(); context.fill(CGRect(x: 200, y: 0, width: 100, height: 100))
        }
    }

    @MainActor private func renderPixels<V: View>(_ view: V) throws -> (Int, Int) -> (UInt8, UInt8, UInt8) {
        let renderer = ImageRenderer(content: view.frame(width: 100, height: 100))
        renderer.scale = 1
        let image = try XCTUnwrap(renderer.cgImage)
        let context = try XCTUnwrap(CGContext(data: nil, width: 100, height: 100, bitsPerComponent: 8, bytesPerRow: 400,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: 100, height: 100))
        let data = try XCTUnwrap(context.data).assumingMemoryBound(to: UInt8.self)
        let bytes = Array(UnsafeBufferPointer(start: data, count: 40000))
        return { x, y in let offset = (y * 100 + x) * 4; return (bytes[offset], bytes[offset + 1], bytes[offset + 2]) }
    }

    func testExamplePacksImport() throws {
        for name in ["paper-sample", "dusk-sample", "geometry-sample"] {
            let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "ricepack"))
            let pack = try RicePack.read(Data(contentsOf: url))
            XCTAssertEqual(pack.manifest.id, name)
        }
    }

    func testMaliciousPackFixturesFailSafely() throws {
        for name in ["traversal", "duplicate-member", "duplicate-json-key", "script-node",
                     "unknown-capability", "compressed", "missing-license", "case-collision",
                     "deep-tree", "hash-mismatch", "missing-asset", "malformed-image",
                     "fake-length", "symlink"] {
            let url = try XCTUnwrap(Bundle(for: Self.self).url(forResource: name, withExtension: "ricepack"))
            XCTAssertThrowsError(try RicePack.read(Data(contentsOf: url)), name)
        }
        let valid = try XCTUnwrap(Bundle(for: Self.self).url(forResource: "valid-image", withExtension: "ricepack"))
        let pack = try RicePack.read(Data(contentsOf: valid))
        XCTAssertEqual(pack.manifest.assets.count, 1)
        let images = RiceImages.load(component: pack.manifest.components[0], theme: pack.manifest) { pack.files[$0.path] }
        XCTAssertNotNil(images["pixel"])
    }

    func testProceduralArtworkExportsPNG() throws {
        for pattern in RicePattern.allCases where pattern != .photo {
            let image = RiceArtwork.render(theme: RicePresets.all[0], size: CGSize(width: 320, height: 640), icon: false, pattern: pattern)
            XCTAssertEqual(image.size.width, 320)
            XCTAssertEqual(image.cgImage?.width, 320)
            XCTAssertNotNil(image.pngData())
        }
    }

    func testContrastCalculation() {
        XCTAssertEqual(RiceContrast.ratio("#000000", "#FFFFFF") ?? 0, 21, accuracy: 0.001)
        XCTAssertEqual(RiceContrast.ratio("#123456", "#123456") ?? 0, 1, accuracy: 0.001)
    }
}
