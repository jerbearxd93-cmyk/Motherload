//
//  ShopOverlays.swift
//  Motherload
//
//  The four surface shops built on the original game's panels: the
//  Propellant Vendor 12000, the Mineral Processor 3000, the Emendation
//  Station 3500 and the AutoBuy 2000. The panel art fills the screen: the
//  scratched iron plate is the backdrop, the original's title bands, buttons,
//  pump and screens are used where they belong, and the controls are laid
//  out for the phone instead of being squeezed onto a small panel.
//

import SwiftUI

private let terminalGreen = Color(red: 0.36, green: 0.95, blue: 0.40)
private let terminalAmber = Color(red: 0.98, green: 0.86, blue: 0.30)

/// A green line of the panel's terminal text.
private func terminal(_ text: String, size: CGFloat, weight: Font.Weight = .bold) -> some View {
    Text(text)
        .font(GameFont.font(.terminal, size: size, weight: weight))
        .foregroundColor(terminalGreen)
        .minimumScaleFactor(0.6)
        .lineLimit(1)
}

// MARK: - The original's panel art

/// The original's scratched iron plate, drawn once for each screen size so
/// the whole screen is the shop panel and no black shows around the art.
private struct ShopMetalBackground: View {
    var body: some View {
        GeometryReader { geo in
            Image(uiImage: ShopMetalArt.image(size: geo.size))
                .resizable()
                .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
    }
}

private enum ShopMetalArt {
    private static var cache: [String: UIImage] = [:]

    static func image(size: CGSize) -> UIImage {
        let key = "\(Int(size.width))x\(Int(size.height))"
        if let cached = cache[key] { return cached }
        let image = draw(size: size)
        cache[key] = image
        return image
    }

    private static func draw(size: CGSize) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            let cg = context.cgContext
            let w = size.width
            let h = size.height

            // The panel's dark iron base.
            cg.setFillColor(UIColor(red: 0.25, green: 0.22, blue: 0.18, alpha: 1).cgColor)
            cg.fill(CGRect(x: 0, y: 0, width: w, height: h))

            var seed: UInt64 = 0x5DEECE66D ^ UInt64(Int(w) * 31 + Int(h) * 17)
            func random() -> CGFloat {
                seed = seed &* 6364136223846793005 &+ 1442695040888963407
                return CGFloat((seed >> 40) & 0xFFFF) / 65535
            }

            // Blotches of rust and grime across the plate.
            for _ in 0..<1400 {
                let x = random() * w
                let y = random() * h
                let r = 8 + random() * 34
                let light = random() > 0.5
                let alpha = 0.02 + random() * 0.05
                cg.setFillColor((light
                    ? UIColor(red: 0.33, green: 0.29, blue: 0.23, alpha: alpha)
                    : UIColor(red: 0.09, green: 0.08, blue: 0.06, alpha: alpha)).cgColor)
                cg.fillEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
            }

            // Scratches, mostly running across the plate.
            for _ in 0..<420 {
                let x = random() * w
                let y = random() * h
                let length = 12 + random() * 100
                let angle = (random() - 0.5) * 0.6
                let light = random() > 0.45
                cg.setStrokeColor((light
                    ? UIColor(white: 0.8, alpha: 0.04 + random() * 0.07)
                    : UIColor(white: 0, alpha: 0.10 + random() * 0.12)).cgColor)
                cg.setLineWidth(0.6 + random() * 1.2)
                cg.move(to: CGPoint(x: x, y: y))
                cg.addLine(to: CGPoint(x: x + cos(angle) * length, y: y + sin(angle) * length))
                cg.strokePath()
            }

            // Pits and flecks of the worn metal.
            for _ in 0..<3000 {
                let x = random() * w
                let y = random() * h
                let side = 1 + random() * 2
                let light = random() > 0.5
                cg.setFillColor((light
                    ? UIColor(white: 0.85, alpha: 0.03 + random() * 0.06)
                    : UIColor(white: 0, alpha: 0.12 + random() * 0.16)).cgColor)
                cg.fill(CGRect(x: x, y: y, width: side, height: side))
            }

            // The plate falls into shadow towards its outer edges.
            if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                         colors: [UIColor(white: 0, alpha: 0).cgColor,
                                                  UIColor(white: 0, alpha: 0.5).cgColor] as CFArray,
                                         locations: [0.45, 1]) {
                let centre = CGPoint(x: w / 2, y: h / 2)
                cg.drawRadialGradient(gradient, startCenter: centre, startRadius: 0,
                                       endCenter: centre, endRadius: hypot(w, h) * 0.62,
                                       options: [])
            }
        }
    }
}

/// A whole bundled picture, kept at its own proportions.
private struct BundledPicture: View {
    let name: String

    var body: some View {
        if let image = PixelArtFactory.bundledImage(name) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
        }
    }
}

/// A crop of one of the original shop pictures, kept at its own proportions.
private struct ArtPicture: View {
    let name: String
    let rect: CGRect

    var body: some View {
        if let image = PixelArtFactory.croppedImage(name, rect) {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
        }
    }
}

/// A crop of the original's art stretched to fill the frame: the corners
/// keep their pixels while the middle and the inner edges give way.
private struct NineSlice: View {
    let name: String
    let rect: CGRect
    let cap: CGFloat

    var body: some View {
        GeometryReader { geo in
            if let image = PixelArtFactory.croppedImage(name, rect) {
                Image(uiImage: image)
                    .resizable(capInsets: EdgeInsets(top: cap, leading: cap,
                                                     bottom: cap, trailing: cap),
                               resizingMode: .stretch)
                    .frame(width: geo.size.width, height: geo.size.height)
            } else {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.black.opacity(0.85))
            }
        }
    }
}

/// The original's small red close box at the top right of every panel.
private struct CloseBox: View {
    let size: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.18, style: .continuous)
                    .fill(Color(red: 0.70, green: 0.20, blue: 0.17))
                RoundedRectangle(cornerRadius: size * 0.18, style: .continuous)
                    .stroke(Color.black.opacity(0.85), lineWidth: 1.5)
                Image(systemName: "xmark")
                    .font(.system(size: size * 0.44, weight: .heavy))
                    .foregroundColor(Color(red: 0.22, green: 0.03, blue: 0.03))
            }
            .frame(width: size, height: size)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close")
    }
}

/// One of the original's shop panels filling the screen: the metal plate
/// behind, the shop's own title band at the top with the close box on it,
/// and the controls below in the room the panel leaves.
private struct ShopFrame<Header: View, Content: View>: View {
    private let art: String
    private let titleBand: CGRect
    private let closeAt: CGPoint
    private let onClose: () -> Void
    private let header: (CGSize, CGFloat) -> Header
    private let content: (CGSize, CGFloat) -> Content
    /// A header the panel draws itself, in place of the art's title band:
    /// given the screen scale it answers the height it needs. Nil keeps the
    /// band cropped from the art.
    private let drawnHeader: ((CGFloat) -> CGFloat)?
    @State private var shown = false

    init(art: String, titleBand: CGRect, closeAt: CGPoint, onClose: @escaping () -> Void,
         @ViewBuilder content: @escaping (CGSize, CGFloat) -> Content) where Header == EmptyView {
        self.art = art
        self.titleBand = titleBand
        self.closeAt = closeAt
        self.onClose = onClose
        self.drawnHeader = nil
        self.header = { _, _ in EmptyView() }
        self.content = content
    }

    init(art: String, titleBand: CGRect, closeAt: CGPoint, onClose: @escaping () -> Void,
         @ViewBuilder header: @escaping (CGSize, CGFloat) -> Header,
         @ViewBuilder content: @escaping (CGSize, CGFloat) -> Content) {
        self.art = art
        self.titleBand = titleBand
        self.closeAt = closeAt
        self.onClose = onClose
        self.drawnHeader = nil
        self.header = header
        self.content = content
    }

    init(art: String, closeAt: CGPoint, onClose: @escaping () -> Void,
         headerHeight: @escaping (CGFloat) -> CGFloat,
         @ViewBuilder header: @escaping (CGSize, CGFloat) -> Header,
         @ViewBuilder content: @escaping (CGSize, CGFloat) -> Content) {
        self.art = art
        self.titleBand = .zero
        self.closeAt = closeAt
        self.onClose = onClose
        self.drawnHeader = headerHeight
        self.header = header
        self.content = content
    }

    var body: some View {
        ZStack {
            ShopMetalBackground()
            GeometryReader { geo in
                let s = geo.size.width / 390
                let band = drawnHeader == nil
                    ? PixelArtFactory.croppedImage(art, titleBand) : nil
                let headerHeight = drawnHeader?(s)
                    ?? band.map { geo.size.width * $0.size.height / $0.size.width }
                    ?? 36 * s
                VStack(spacing: 0) {
                    ZStack {
                        if let band {
                            Image(uiImage: band)
                                .resizable()
                                .frame(width: geo.size.width, height: headerHeight)
                        }
                        header(CGSize(width: geo.size.width, height: headerHeight), s)
                    }
                    .frame(width: geo.size.width, height: headerHeight)
                    content(CGSize(width: geo.size.width, height: geo.size.height - headerHeight), s)
                        .frame(width: geo.size.width, height: geo.size.height - headerHeight)
                }
                .overlay(alignment: .topLeading) {
                    CloseBox(size: 34 * s, action: onClose)
                        .position(x: geo.size.width * closeAt.x, y: headerHeight * closeAt.y)
                }
            }
        }
        .scaleEffect(shown ? 1 : 0.92)
        .opacity(shown ? 1 : 0)
        .onAppear {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                shown = true
            }
        }
    }
}

// MARK: - Dispatcher

struct ShopOverlay: View {
    let kind: BuildingKind
    let onClose: () -> Void

    var body: some View {
        switch kind {
        case .fuelStation:
            FuelShopPanel(onClose: onClose)
        case .mineralProcessor:
            SellShopPanel(onClose: onClose)
        case .junkShop:
            JunkShopPanel(onClose: onClose)
        case .upgradeShop:
            UpgradeShopPanel(onClose: onClose)
        }
    }
}

// MARK: - Propellant Vendor 12000

struct FuelShopPanel: View {
    @EnvironmentObject var model: GameViewModel
    let onClose: () -> Void
    @State private var shown = false

    private static let art = "shop_fuel"
    /// The plate's own size, in its pixels.
    private static let artSize = CGSize(width: 492, height: 396)
    /// The plate's gauge tube: the dark stretches of the tube between its
    /// metal straps, and the tube's run from top to bottom for the level.
    private static let tubeSegments: [CGRect] = [
        CGRect(x: 78, y: 119, width: 28, height: 42),
        CGRect(x: 78, y: 174, width: 28, height: 71),
        CGRect(x: 78, y: 259, width: 28, height: 40),
    ]
    private static let tubeTop: CGFloat = 119
    private static let tubeBottom: CGFloat = 299
    /// The black box at the bottom left where the fuel reading goes.
    private static let readout = CGRect(x: 49, y: 319, width: 86, height: 23)
    /// The plate's five red buttons, at the places they are painted: the
    /// dollar amounts and the fill-tank button.
    private static let buyButtons: [(rect: CGRect, dollars: Int)] = [
        (CGRect(x: 260, y: 98, width: 77, height: 51), 5),
        (CGRect(x: 375, y: 98, width: 76, height: 51), 10),
        (CGRect(x: 260, y: 186, width: 77, height: 51), 25),
        (CGRect(x: 372, y: 186, width: 77, height: 51), 50),
        (CGRect(x: 264, y: 274, width: 184, height: 51), 0),
    ]
    /// The red close box painted on the plate's top corner.
    private static let closeCentre = CGPoint(x: 469.5, y: 22)

    var body: some View {
        ZStack {
            ShopMetalBackground()
            GeometryReader { geo in
                let s = geo.size.width / 390
                let plateWidth = geo.size.width
                let plateHeight = plateWidth * Self.artSize.height / Self.artSize.width
                let px = plateWidth / Self.artSize.width

                VStack(spacing: 12 * s) {
                    ZStack(alignment: .topLeading) {
                        if let plate = PixelArtFactory.bundledImage(Self.art) {
                            Image(uiImage: plate)
                                .resizable()
                                .frame(width: plateWidth, height: plateHeight)
                        }
                        gaugeFill(px: px)
                        readoutView(px: px, s: s)
                        buyTaps(px: px)
                        CloseBox(size: 34 * s, action: onClose)
                            .position(x: Self.closeCentre.x * px, y: Self.closeCentre.y * px)
                    }
                    .frame(width: plateWidth, height: plateHeight)

                    if let message = model.statusMessage {
                        terminal(message, size: 18 * s, weight: .regular)
                            .padding(.horizontal, 16 * s)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .scaleEffect(shown ? 1 : 0.92)
        .opacity(shown ? 1 : 0)
        .onAppear {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                shown = true
            }
        }
    }

    /// The amber fuel level in the plate's own gauge tube, filled from the
    /// bottom up to the tank's level.
    @ViewBuilder
    private func gaugeFill(px: CGFloat) -> some View {
        let level = CGFloat(min(1, max(0, model.fuelFraction)))
        let liquidTop = Self.tubeBottom - (Self.tubeBottom - Self.tubeTop) * level
        ForEach(0..<Self.tubeSegments.count, id: \.self) { index in
            let segment = Self.tubeSegments[index]
            let top = max(segment.minY, liquidTop)
            let height = max(0, segment.maxY - top)
            if height > 0 {
                Rectangle()
                    .fill(Color(red: 0.86, green: 0.62, blue: 0.20))
                    .frame(width: (segment.width - 4) * px, height: height * px)
                    .position(x: segment.midX * px, y: (top + height / 2) * px)
            }
        }
    }

    /// The fuel in the tank written in the plate's own black box.
    private func readoutView(px: CGFloat, s: CGFloat) -> some View {
        Text("\(Int(model.fuel)) L")
            .font(GameFont.font(.terminal, size: 16 * s))
            .foregroundColor(terminalGreen)
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .frame(width: (Self.readout.width - 8) * px, height: Self.readout.height * px)
            .position(x: Self.readout.midX * px, y: Self.readout.midY * px)
    }

    /// The plate's own buttons as the taps: the dollar amounts buy that much
    /// fuel and Fill Tank fills the tank.
    private func buyTaps(px: CGFloat) -> some View {
        ForEach(0..<Self.buyButtons.count, id: \.self) { index in
            let button = Self.buyButtons[index]
            Button {
                if button.dollars > 0 {
                    model.buyFuel(dollars: button.dollars)
                } else {
                    model.fillFuelTank()
                }
            } label: {
                Color.clear.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(width: button.rect.width * px, height: button.rect.height * px)
            .position(x: button.rect.midX * px, y: button.rect.midY * px)
        }
    }
}

// MARK: - Mineral Processor 3000

struct SellShopPanel: View {
    @EnvironmentObject var model: GameViewModel
    let onClose: () -> Void
    @State private var sold: Int? = nil
    @State private var shown = false

    private static let art = "shop_sell"
    /// The plate's own size, in its pixels.
    private static let artSize = CGSize(width: 533, height: 398)
    /// The plate's screen where the ore table is laid out, in its pixels.
    private static let screen = CGRect(x: 61, y: 61, width: 409, height: 290)
    /// The red close box painted on the plate's top corner.
    private static let closeCentre = CGPoint(x: 488, y: 23)

    private struct Line: Identifiable {
        let ore: OreKind
        let count: Int
        var id: String { ore.rawValue }
    }

    private var lines: [Line] {
        model.save.cargo.compactMap { key, count in
            guard let ore = OreKind(rawValue: key), count > 0 else { return nil }
            return Line(ore: ore, count: count)
        }
        .sorted { $0.ore.value > $1.ore.value }
    }

    var body: some View {
        ZStack {
            ShopMetalBackground()
            GeometryReader { geo in
                let s = geo.size.width / 390
                let plateWidth = geo.size.width
                let plateHeight = plateWidth * Self.artSize.height / Self.artSize.width
                let px = plateWidth / Self.artSize.width
                let tableWidth = (Self.screen.width - 26) * px
                let tableHeight = (Self.screen.height - 26) * px

                VStack(spacing: 0) {
                    ZStack(alignment: .topLeading) {
                        if let plate = PixelArtFactory.bundledImage(Self.art) {
                            Image(uiImage: plate)
                                .resizable()
                                .frame(width: plateWidth, height: plateHeight)
                        }
                        oreTable(s: s)
                            .frame(width: tableWidth, height: tableHeight)
                            .position(x: Self.screen.midX * px, y: Self.screen.midY * px)
                        if let total = sold {
                            soldDialog(total: total, s: s)
                                .position(x: Self.screen.midX * px, y: Self.screen.midY * px)
                        }
                        CloseBox(size: 34 * s, action: onClose)
                            .position(x: Self.closeCentre.x * px, y: Self.closeCentre.y * px)
                    }
                    .frame(width: plateWidth, height: plateHeight)
                    Spacer(minLength: 0)
                }
            }
        }
        .scaleEffect(shown ? 1 : 0.92)
        .opacity(shown ? 1 : 0)
        .onAppear {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                shown = true
            }
        }
    }

    /// The ore table the original lays out in the screen: a header row of
    /// Cargo Bay, Qty., Value and Total Value, a row for each ore, and the
    /// cargo total under Total Value beside the tappable [SELL ALL].
    private func oreTable(s: CGFloat) -> some View {
        let gap = 6 * s
        let qtyWidth = 28 * s
        let valueWidth = 46 * s
        let totalWidth = 86 * s

        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: gap) {
                terminal("Cargo Bay", size: 12 * s)
                    .frame(maxWidth: .infinity, alignment: .leading)
                terminal("Qty.", size: 12 * s)
                    .frame(width: qtyWidth, alignment: .trailing)
                terminal("Value", size: 12 * s)
                    .frame(width: valueWidth, alignment: .trailing)
                terminal("Total Value", size: 12 * s)
                    .frame(width: totalWidth, alignment: .trailing)
            }
            Rectangle()
                .fill(terminalGreen.opacity(0.35))
                .frame(height: 1)
                .padding(.vertical, 5 * s)

            if lines.isEmpty {
                Spacer(minLength: 0)
                terminal("The cargo bay is empty.", size: 17 * s)
                    .frame(maxWidth: .infinity, alignment: .center)
                Spacer(minLength: 0)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 6 * s) {
                        ForEach(lines) { line in
                            HStack(spacing: gap) {
                                HStack(spacing: 4 * s) {
                                    BundledPicture(name: "cargo_\(line.ore.rawValue)")
                                        .frame(width: 20 * s, height: 20 * s)
                                    terminal(line.ore.displayName, size: 13 * s)
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                terminal("\(line.count)", size: 13 * s)
                                    .frame(width: qtyWidth, alignment: .trailing)
                                terminal("$\(line.ore.value)", size: 13 * s)
                                    .frame(width: valueWidth, alignment: .trailing)
                                terminal("$\((line.ore.value * line.count).formatted())", size: 13 * s)
                                    .frame(width: totalWidth, alignment: .trailing)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                Spacer(minLength: 0)
            }

            HStack(spacing: gap) {
                Button {
                    let total = model.sellCargo()
                    if total > 0 { sold = total }
                } label: {
                    terminal("[SELL ALL]", size: 17 * s)
                        .opacity(model.cargoValue() > 0 ? 1 : 0.4)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(model.cargoValue() == 0)
                Spacer(minLength: 0)
                terminal("$\(model.cargoValue().formatted())", size: 17 * s)
                    .frame(width: totalWidth, alignment: .trailing)
            }
        }
    }

    /// "Sold all minerals for $480" with the original's OK.
    private func soldDialog(total: Int, s: CGFloat) -> some View {
        VStack(spacing: 10 * s) {
            terminal("Sold all\nminerals for\n$\(total)", size: 21 * s)
                .multilineTextAlignment(.center)
                .lineLimit(4)
            Button {
                sold = nil
            } label: {
                Text("OK")
                    .font(GameFont.font(.terminal, size: 19 * s))
                    .foregroundColor(terminalAmber)
                    .frame(width: 100 * s, height: 42 * s)
                    .background(RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Color(red: 0.16, green: 0.42, blue: 0.20)))
                    .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .stroke(Color.black.opacity(0.8), lineWidth: 1.5))
            }
            .buttonStyle(.plain)
        }
        .padding(18 * s)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(Color(red: 0.10, green: 0.13, blue: 0.10)))
        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous)
            .stroke(Color(white: 0.45), lineWidth: 2))
    }
}

// MARK: - Emendation Station 3500

struct JunkShopPanel: View {
    @EnvironmentObject var model: GameViewModel
    let onClose: () -> Void
    @State private var selected: ConsumableKind = .dynamite
    @State private var shown = false

    private static let art = "shop_items"
    /// The plate's own size, in its pixels.
    private static let artSize = CGSize(width: 550, height: 400)
    /// The items screen's dark window, in the plate's pixels.
    private static let itemsScreen = CGRect(x: 52, y: 95, width: 211, height: 240)
    /// The plate's hull gauge bar: its dark stretches between the metal
    /// straps, and the bar's ends for the hull level.
    private static let gaugeSegments: [CGRect] = [
        CGRect(x: 299, y: 96, width: 40, height: 26),
        CGRect(x: 353, y: 96, width: 71, height: 26),
        CGRect(x: 438, y: 96, width: 41, height: 26),
    ]
    private static let gaugeLeft: CGFloat = 299
    private static let gaugeRight: CGFloat = 479
    /// The black box under the gauge where the hull reading goes.
    private static let readout = CGRect(x: 346, y: 145, width: 86, height: 22)
    /// The plate's buttons, at the places they are painted: BUY under the
    /// items screen, the four repair amounts and the total repair. Each tap
    /// reaches a few pixels past the painted edge so a thumb can hit it.
    private static let buyButton = CGRect(x: 97, y: 348, width: 110, height: 46)
    private static let repairButtons: [(rect: CGRect, dollars: Int)] = [
        (CGRect(x: 286, y: 179, width: 91, height: 55), 50),
        (CGRect(x: 399, y: 179, width: 91, height: 55), 100),
        (CGRect(x: 286, y: 247, width: 91, height: 55), 200),
        (CGRect(x: 399, y: 247, width: 91, height: 55), 500),
    ]
    private static let totalRepairButton = CGRect(x: 287, y: 316, width: 202, height: 55)
    /// The red close box painted on the plate's top corner.
    private static let closeCentre = CGPoint(x: 498.5, y: 26)

    var body: some View {
        ZStack {
            ShopMetalBackground()
            GeometryReader { geo in
                let s = geo.size.width / 390
                let plateWidth = geo.size.width
                let plateHeight = plateWidth * Self.artSize.height / Self.artSize.width
                let px = plateWidth / Self.artSize.width

                VStack(spacing: 12 * s) {
                    ZStack(alignment: .topLeading) {
                        if let plate = PixelArtFactory.bundledImage(Self.art) {
                            Image(uiImage: plate)
                                .resizable()
                                .frame(width: plateWidth, height: plateHeight)
                        }
                        itemsList(s: s)
                            .frame(width: (Self.itemsScreen.width - 10) * px,
                                   height: (Self.itemsScreen.height - 12) * px)
                            .position(x: Self.itemsScreen.midX * px, y: Self.itemsScreen.midY * px)
                        gaugeFill(px: px)
                        readoutView(px: px, s: s)
                        buttonTaps(px: px)
                        CloseBox(size: 34 * s, action: onClose)
                            .position(x: Self.closeCentre.x * px, y: Self.closeCentre.y * px)
                    }
                    .frame(width: plateWidth, height: plateHeight)

                    if let message = model.statusMessage {
                        terminal(message, size: 18 * s, weight: .regular)
                            .padding(.horizontal, 16 * s)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .scaleEffect(shown ? 1 : 0.92)
        .opacity(shown ? 1 : 0)
        .onAppear {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                shown = true
            }
        }
    }

    /// The consumables listed in the plate's items screen: each name with
    /// its price in green, the picked one lit.
    private func itemsList(s: CGFloat) -> some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(spacing: 4 * s) {
                ForEach(ConsumableKind.allCases) { item in
                    Button {
                        selected = item
                    } label: {
                        HStack(spacing: 3 * s) {
                            terminal(item.displayName, size: 11 * s)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            terminal("$\(item.price.formatted())", size: 11 * s)
                        }
                        .padding(.vertical, 3 * s)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .fill(selected == item ? terminalGreen.opacity(0.26) : Color.clear))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// The green hull level in the plate's own gauge bar, filled from the
    /// left up to the hull's level.
    @ViewBuilder
    private func gaugeFill(px: CGFloat) -> some View {
        let level = CGFloat(min(1, max(0, model.hullFraction)))
        let liquidRight = Self.gaugeLeft + (Self.gaugeRight - Self.gaugeLeft) * level
        ForEach(0..<Self.gaugeSegments.count, id: \.self) { index in
            let segment = Self.gaugeSegments[index]
            let width = max(0, min(segment.maxX, liquidRight) - segment.minX)
            if width > 0 {
                Rectangle()
                    .fill(terminalGreen)
                    .frame(width: width * px, height: (segment.height - 8) * px)
                    .position(x: (segment.minX + width / 2) * px, y: segment.midY * px)
            }
        }
    }

    /// The hull in its points written in the plate's own black box.
    private func readoutView(px: CGFloat, s: CGFloat) -> some View {
        Text("\(Int(model.hull))/\(Int(model.maxHull)) hp")
            .font(GameFont.font(.terminal, size: 10 * s))
            .foregroundColor(terminalGreen)
            .minimumScaleFactor(0.5)
            .lineLimit(1)
            .frame(width: (Self.readout.width - 8) * px, height: Self.readout.height * px)
            .position(x: Self.readout.midX * px, y: Self.readout.midY * px)
    }

    /// The plate's own buttons as the taps: BUY under the items screen, the
    /// four repair amounts and the total repair.
    private func buttonTaps(px: CGFloat) -> some View {
        Group {
            Button {
                model.buy(selected)
            } label: {
                Color.clear.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(width: Self.buyButton.width * px, height: Self.buyButton.height * px)
            .position(x: Self.buyButton.midX * px, y: Self.buyButton.midY * px)

            ForEach(0..<Self.repairButtons.count, id: \.self) { index in
                let button = Self.repairButtons[index]
                Button {
                    model.repairHull(dollars: button.dollars)
                } label: {
                    Color.clear.contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .frame(width: button.rect.width * px, height: button.rect.height * px)
                .position(x: button.rect.midX * px, y: button.rect.midY * px)
            }

            Button {
                model.totalRepair()
            } label: {
                Color.clear.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .frame(width: Self.totalRepairButton.width * px,
                   height: Self.totalRepairButton.height * px)
            .position(x: Self.totalRepairButton.midX * px,
                      y: Self.totalRepairButton.midY * px)
        }
    }
}

// MARK: - AutoBuy 2000

struct UpgradeShopPanel: View {
    @EnvironmentObject var model: GameViewModel
    let onClose: () -> Void
    @State private var category: UpgradeCategory? = nil
    @State private var selected: Int? = nil

    private static let art = "shop_upgrades"

    /// The header's pieces in the art's own pixels: the LCD between its gears,
    /// the AutoBuy logo, the LCD's dark window, and the seven category buttons.
    private static let lcdCrop = CGRect(x: 34, y: 12, width: 180, height: 38)
    private static let lcdWindow = CGRect(x: 65, y: 22, width: 121, height: 22)
    private static let logoCrop = CGRect(x: 212, y: 6, width: 268, height: 90)
    private static let buttonCrops: [CGRect] = [
        CGRect(x: 34, y: 58, width: 25, height: 24),
        CGRect(x: 60, y: 58, width: 25, height: 24),
        CGRect(x: 86, y: 58, width: 25, height: 24),
        CGRect(x: 113, y: 58, width: 25, height: 24),
        CGRect(x: 139, y: 58, width: 25, height: 24),
        CGRect(x: 165, y: 58, width: 25, height: 24),
        CGRect(x: 192, y: 58, width: 33, height: 24),
    ]
    /// Heights of the header's two rows, in points at the base screen width.
    private static let lcdHeight: CGFloat = 38
    private static let buttonHeight: CGFloat = 40

    /// The header holds the LCD row, the row of category buttons and their
    /// padding.
    private static func headerHeight(_ s: CGFloat) -> CGFloat {
        (8 + lcdHeight + 8 + buttonHeight + 6) * s
    }

    var body: some View {
        ShopFrame(art: Self.art,
                  closeAt: CGPoint(x: 0.955, y: 0.27),
                  onClose: onClose,
                  headerHeight: Self.headerHeight) { headerSize, s in
            upgradesHeader(headerSize.width, s)
        } content: { size, s in
            let w = size.width
            let h = size.height
            NineSlice(name: Self.art,
                      rect: CGRect(x: 30, y: 115, width: 434, height: 248),
                      cap: 30)
                .frame(width: w - 14 * s, height: h - 8 * s)
                .overlay {
                    if let category {
                        categoryScreen(category, width: w - 14 * s, height: h - 8 * s, s)
                    } else {
                        welcomeScreen(s)
                    }
                }
        }
    }

    /// The AutoBuy 2000's own header laid out for the phone: the LCD with
    /// its display and the logo on top, then the seven category buttons at a
    /// size a thumb can hit.
    private func upgradesHeader(_ width: CGFloat, _ s: CGFloat) -> some View {
        VStack(spacing: 8 * s) {
            HStack(alignment: .center, spacing: 8 * s) {
                lcdView(s)
                Spacer(minLength: 0)
                let logoHeight = 34 * s
                ArtPicture(name: Self.art, rect: Self.logoCrop)
                    .frame(width: Self.logoCrop.width / Self.logoCrop.height * logoHeight,
                           height: logoHeight)
            }
            .padding(.trailing, 34 * s)

            HStack(spacing: 3 * s) {
                ForEach(UpgradeCategory.allCases, id: \.self) { item in
                    let index = UpgradeCategory.allCases.firstIndex(of: item) ?? 0
                    let crop = Self.buttonCrops[min(index, Self.buttonCrops.count - 1)]
                    let height = Self.buttonHeight * s
                    Button {
                        category = item
                        selected = nil
                    } label: {
                        ArtPicture(name: Self.art, rect: crop)
                            .frame(width: crop.width / crop.height * height, height: height)
                            .overlay(
                                RoundedRectangle(cornerRadius: 4 * s, style: .continuous)
                                    .stroke(terminalGreen.opacity(category == item ? 0.95 : 0.001),
                                            lineWidth: 2.5 * s)
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal, 12 * s)
        .padding(.top, 8 * s)
        .frame(width: width, height: Self.headerHeight(s), alignment: .top)
    }

    /// The LCD between its gears, with the category being browsed written in
    /// its window.
    private func lcdView(_ s: CGFloat) -> some View {
        let crop = Self.lcdCrop
        let height = Self.lcdHeight * s
        let scale = height / crop.height
        let width = crop.width * scale
        let window = Self.lcdWindow
        return ZStack {
            ArtPicture(name: Self.art, rect: crop)
                .frame(width: width, height: height)
            terminal(category?.displayName.uppercased() ?? " ", size: 15 * s)
                .frame(width: window.width * scale * 0.96, height: window.height * scale)
                .position(x: (window.midX - crop.minX) * scale,
                          y: (window.midY - crop.minY) * scale)
        }
        .frame(width: width, height: height)
    }

    private func welcomeScreen(_ s: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 16 * s) {
            Text("Welcome to the upgrades shop!")
                .font(GameFont.font(.terminal, size: 26 * s))
                .foregroundColor(terminalGreen)
                .minimumScaleFactor(0.6)
                .lineLimit(2)
            Text("If you're looking to enhance your digging machine, you've come to the right place! Use the buttons above to browse the different upgrade categories.")
                .font(GameFont.font(.terminal, size: 19 * s))
                .foregroundColor(terminalGreen)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .padding(22 * s)
    }

    private func categoryScreen(_ category: UpgradeCategory, width: CGFloat, height: CGFloat,
                                _ s: CGFloat) -> some View {
        let fitted = model.tier(category)
        let options: [Int] = fitted < category.maxTier ? Array((fitted + 1)...category.maxTier) : []
        let columns = Array(repeating: GridItem(.flexible(), spacing: 10 * s), count: 3)

        return VStack(alignment: .leading, spacing: 12 * s) {
            // The part in the machine now.
            HStack(alignment: .center, spacing: 12 * s) {
                BundledPicture(name: "upgrade_\(category.rawValue)_\(fitted)")
                    .frame(width: 68 * s, height: 68 * s)
                VStack(alignment: .leading, spacing: 4 * s) {
                    terminal("CURRENT", size: 16 * s)
                    terminal(category.name(forTier: fitted), size: 20 * s)
                    terminal(category.formattedValue(tier: fitted), size: 18 * s, weight: .regular)
                }
                Spacer(minLength: 0)
            }

            // The parts this category can still fit.
            terminal("AVAILABLE UPGRADES:", size: 16 * s)
            if options.isEmpty {
                terminal("Nothing left to buy here.", size: 19 * s, weight: .regular)
            } else {
                LazyVGrid(columns: columns, spacing: 10 * s) {
                    ForEach(options, id: \.self) { option in
                        Button {
                            selected = option
                        } label: {
                            BundledPicture(name: "upgrade_\(category.rawValue)_\(option)")
                                .frame(maxWidth: .infinity)
                                .frame(height: 86 * s)
                                .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(selected == option
                                        ? terminalGreen.opacity(0.18)
                                        : Color.black.opacity(0.35)))
                                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .stroke(terminalGreen.opacity(selected == option ? 1 : 0.45),
                                            style: StrokeStyle(lineWidth: selected == option ? 2.5 : 1,
                                                                dash: selected == option ? [] : [4, 4])))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }

            Spacer(minLength: 0)

            // The chosen part and its purchase, or a hint to pick one.
            if let option = selected, options.contains(option) {
                HStack(alignment: .center, spacing: 10 * s) {
                    VStack(alignment: .leading, spacing: 3 * s) {
                        terminal(category.name(forTier: option), size: 20 * s)
                        terminal("\(category.formattedValue(tier: option)) · $\(category.price(forTier: option).formatted())",
                                 size: 18 * s, weight: .regular)
                    }
                    Spacer(minLength: 0)
                    Button {
                        model.buyUpgrade(category, to: option)
                        selected = nil
                    } label: {
                        Text("PURCHASE")
                            .font(GameFont.font(.terminal, size: 19 * s))
                            .foregroundColor(terminalAmber)
                            .frame(width: 140 * s, height: 50 * s)
                            .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .fill(Color(red: 0.34, green: 0.12, blue: 0.10)))
                            .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous)
                                .stroke(Color.black.opacity(0.8), lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                }
            } else if !options.isEmpty {
                terminal("Pick an upgrade above.", size: 18 * s, weight: .regular)
            }

            if let message = model.statusMessage {
                terminal(message, size: 16 * s, weight: .regular)
            }
        }
        .padding(22 * s)
        .frame(width: width, height: height, alignment: .topLeading)
    }
}
