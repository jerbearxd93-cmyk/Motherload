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

/// The shared fit for the four full-screen panels, so each one sits cleanly
/// on every iPhone from the smallest (320–375 point) screens to the largest
/// (430 point) ones.
private struct ShopFit {
    let width: CGFloat
    let height: CGFloat
    /// Type and spacing scale: 1 on the 390 point design, kept between 0.85
    /// and 1.08 and eased down on short screens so text stays readable and
    /// never swells and clips on the biggest phones.
    let s: CGFloat

    init(_ size: CGSize) {
        width = size.width
        height = size.height
        let byWidth = size.width / 390
        let byHeight = size.height / 700
        s = min(1.08, max(0.85, min(byWidth, byHeight)))
    }

    /// One plate pixel in points. The art fills the width at its own
    /// proportions, but is never scaled so large that the plate would run off
    /// a short screen.
    func artScale(artSize: CGSize) -> CGFloat {
        min(width / artSize.width, height / artSize.height)
    }
}

/// The closest a shop button gets to the finger: 44 points, Apple's smallest
/// comfortable tap target, on every phone.
private let shopTap: CGFloat = 44

/// Centres the close box on the panel's corner while keeping its whole tap
/// area inside the panel, however narrow the phone is.
private func closePosition(_ centre: CGPoint, px: CGFloat, size: CGFloat,
                           in bounds: CGSize) -> CGPoint {
    let half = max(shopTap, size) / 2
    let x = min(max(centre.x * px, half), max(half, bounds.width - half))
    let y = min(max(centre.y * px, half), max(half, bounds.height - half))
    return CGPoint(x: x, y: y)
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

/// The original's small red close box at the top right of every panel. The box
/// is drawn at the panel's own scale, inside a full 44 point tap area so it
/// stays easy to hit on the smallest phones.
private struct CloseBox: View {
    let size: CGFloat
    let action: () -> Void

    var body: some View {
        let tap = max(shopTap, size)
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
            .frame(width: tap, height: tap)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close")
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
    /// The plate's title band, cut from the top of the plate.
    private static let band = CGRect(x: 0, y: 0, width: 492, height: 50)
    /// The red close box painted on the band's corner, in the plate's pixels.
    private static let closeCentre = CGPoint(x: 469.5, y: 22)
    /// The plate's pump, at its own pixels.
    private static let pump = CGRect(x: 140, y: 88, width: 100, height: 308)
    /// The plate's five red buttons, at their own pixels: the dollar amounts
    /// and the fill-tank button.
    private static let buyButtons: [(rect: CGRect, dollars: Int)] = [
        (CGRect(x: 260, y: 98, width: 77, height: 51), 5),
        (CGRect(x: 375, y: 98, width: 76, height: 51), 10),
        (CGRect(x: 260, y: 186, width: 77, height: 51), 25),
        (CGRect(x: 372, y: 186, width: 77, height: 51), 50),
        (CGRect(x: 264, y: 274, width: 184, height: 51), 0),
    ]

    var body: some View {
        ZStack {
            ShopMetalBackground()
            GeometryReader { geo in
                let fit = ShopFit(geo.size)
                let s = fit.s
                let px = fit.artScale(artSize: Self.artSize)
                let width = Self.artSize.width * px
                let bandHeight = Self.band.height * px

                VStack(spacing: 0) {
                    // The Propellant Vendor 12000 band across the top.
                    ZStack(alignment: .topLeading) {
                        if let image = PixelArtFactory.croppedImage(Self.art, Self.band) {
                            Image(uiImage: image)
                                .resizable()
                                .frame(width: width, height: bandHeight)
                        }
                        CloseBox(size: 34 * s, action: onClose)
                            .position(closePosition(Self.closeCentre, px: px, size: 34 * s,
                                                    in: CGSize(width: width, height: bandHeight)))
                    }
                    .frame(width: width, height: bandHeight)

                    // The panel's controls on the plate's metal, down to the
                    // bottom edge: the gauge on the left, the pump in the
                    // middle and the buttons down the right.
                    HStack(alignment: .top, spacing: 12 * s) {
                        gaugeColumn(s: s)
                        pumpView(px: px)
                        Spacer(minLength: 0)
                        buttonColumn(px: px, s: s)
                    }
                    .padding(.horizontal, 12 * s)
                    .padding(.top, 16 * s)
                    .padding(.bottom, 8 * s)
                    .frame(maxHeight: .infinity, alignment: .top)

                    if let message = model.statusMessage {
                        terminal(message, size: 17 * s, weight: .regular)
                            .padding(.horizontal, 14 * s)
                            .padding(.bottom, 10 * s)
                    }
                }
                .frame(width: width)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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

    /// The Current Fuel label, the tall gauge tube and the black fuel box
    /// under it, running down the left of the panel.
    private func gaugeColumn(s: CGFloat) -> some View {
        VStack(spacing: 8 * s) {
            Text("Current Fuel")
                .font(GameFont.font(.hud, size: 12 * s))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.6), radius: 1, x: 0, y: 1)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            FuelGaugeView(fraction: model.fuelFraction)
                .frame(width: 34 * s)
                .frame(maxHeight: .infinity)
            Text("\(Int(model.fuel)) L")
                .font(GameFont.font(.terminal, size: 15 * s))
                .foregroundColor(terminalGreen)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .frame(height: 28 * s)
                .background(RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(Color.black.opacity(0.92)))
                .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .stroke(Color(white: 0.45), lineWidth: 2))
        }
        .frame(width: 92 * s, alignment: .top)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    /// The plate's own pump, at its own pixels, in the middle of the panel.
    private func pumpView(px: CGFloat) -> some View {
        Group {
            if let image = PixelArtFactory.croppedImage(Self.art, Self.pump) {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.none)
                    .frame(width: Self.pump.width * px, height: Self.pump.height * px)
            } else {
                Color.clear.frame(width: Self.pump.width * px, height: Self.pump.height * px)
            }
        }
    }

    /// The plate's five red buttons at their own pixels, down the right of
    /// the panel: the dollar amounts and the fill-tank button.
    private func buttonColumn(px: CGFloat, s: CGFloat) -> some View {
        let fillWidth = Self.buyButtons[4].rect.width * px
        return VStack(spacing: 10 * s) {
            HStack(spacing: 0) {
                buyButton(0, px: px)
                Spacer(minLength: 0)
                buyButton(1, px: px)
            }
            HStack(spacing: 0) {
                buyButton(2, px: px)
                Spacer(minLength: 0)
                buyButton(3, px: px)
            }
            buyButton(4, px: px)
        }
        .frame(width: fillWidth)
        .frame(maxHeight: .infinity, alignment: .center)
    }

    private func buyButton(_ index: Int, px: CGFloat) -> some View {
        let button = Self.buyButtons[index]
        let width = button.rect.width * px
        let height = button.rect.height * px
        return Button {
            if button.dollars > 0 {
                model.buyFuel(dollars: button.dollars)
            } else {
                model.fillFuelTank()
            }
        } label: {
            Group {
                if let image = PixelArtFactory.croppedImage(Self.art, button.rect) {
                    Image(uiImage: image)
                        .resizable()
                        .interpolation(.none)
                        .frame(width: width, height: height)
                } else {
                    Color.clear.frame(width: width, height: height)
                }
            }
            .frame(width: max(width, shopTap), height: max(height, shopTap))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The original's fuel gauge: a dark glass tube with metal caps, filled to
/// the tank's level in the original's amber.
private struct FuelGaugeView: View {
    let fraction: Double

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let cap = min(w * 0.42, h * 0.06)
            let tube = max(10, h - cap * 2)
            let inset = w * 0.16
            let level = CGFloat(min(1, max(0, fraction)))

            ZStack {
                ZStack(alignment: .bottom) {
                    RoundedRectangle(cornerRadius: w * 0.44, style: .continuous)
                        .fill(Color(red: 0.03, green: 0.03, blue: 0.03))
                        .frame(width: w, height: tube)
                    RoundedRectangle(cornerRadius: w * 0.28, style: .continuous)
                        .fill(Color(red: 0.86, green: 0.62, blue: 0.20))
                        .frame(width: w - inset * 2,
                               height: max(0, (tube - inset * 2) * level))
                        .padding(.bottom, inset)
                }
                .frame(width: w, height: tube)
                .overlay(RoundedRectangle(cornerRadius: w * 0.44, style: .continuous)
                    .stroke(Color(white: 0.42), lineWidth: 2)
                    .frame(width: w, height: tube))
            }
            .frame(width: w, height: h)
            .overlay(alignment: .top) { capBar(width: w, height: cap) }
            .overlay(alignment: .bottom) { capBar(width: w, height: cap) }
        }
    }

    private func capBar(width: CGFloat, height: CGFloat) -> some View {
        Capsule()
            .fill(Color(white: 0.52))
            .frame(width: width * 0.86, height: height)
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
    /// The plate as it fills the screen: the band, the top gears and the top
    /// of the screen; the middle with the pipes either side of the screen,
    /// which gives way to fill the height; and the bottom with the bottom
    /// gears and the rail.
    private static let topBand = CGRect(x: 0, y: 0, width: 533, height: 112)
    private static let middleBand = CGRect(x: 0, y: 112, width: 533, height: 168)
    private static let bottomBand = CGRect(x: 0, y: 280, width: 533, height: 118)
    /// The screen's dark glass where the ore table is laid out, in the
    /// plate's pixels.
    private static let screen = CGRect(x: 65, y: 64, width: 405, height: 286)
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
                let fit = ShopFit(geo.size)
                let s = fit.s
                let px = fit.artScale(artSize: Self.artSize)
                let width = Self.artSize.width * px
                let height = geo.size.height
                let topHeight = Self.topBand.height * px
                let bottomHeight = Self.bottomBand.height * px
                let middleHeight = max(0, height - topHeight - bottomHeight)
                let tableLeft = (Self.screen.minX + 12) * px
                let tableRight = (Self.screen.maxX - 12) * px
                let tableTop = (Self.screen.minY + 12) * px
                let tableBottom = height - (Self.artSize.height - Self.screen.maxY + 12) * px
                let tableWidth = tableRight - tableLeft
                let tableHeight = max(0, tableBottom - tableTop)

                ZStack(alignment: .topLeading) {
                    if let top = PixelArtFactory.croppedImage(Self.art, Self.topBand) {
                        Image(uiImage: top)
                            .resizable()
                            .frame(width: width, height: topHeight)
                    }
                    if let middle = PixelArtFactory.croppedImage(Self.art, Self.middleBand) {
                        Image(uiImage: middle)
                            .resizable()
                            .frame(width: width, height: middleHeight)
                            .offset(y: topHeight)
                    }
                    if let bottom = PixelArtFactory.croppedImage(Self.art, Self.bottomBand) {
                        Image(uiImage: bottom)
                            .resizable()
                            .frame(width: width, height: bottomHeight)
                            .offset(y: topHeight + middleHeight)
                    }

                    // The ore table in the tall screen, with the sold dialog
                    // over it.
                    ZStack {
                        oreTable(s: s, width: tableWidth)
                        if let total = sold {
                            soldDialog(total: total, s: s)
                        }
                    }
                    .frame(width: tableWidth, height: tableHeight)
                    .position(x: (tableLeft + tableRight) / 2,
                              y: tableTop + tableHeight / 2)

                    CloseBox(size: 34 * s, action: onClose)
                        .position(closePosition(Self.closeCentre, px: px, size: 34 * s,
                                                in: CGSize(width: width, height: height)))
                }
                .frame(width: width, height: height)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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
    private func oreTable(s: CGFloat, width tableWidth: CGFloat) -> some View {
        let gap = 6 * s
        let qtyWidth = max(24 * s, tableWidth * 0.10)
        let valueWidth = max(38 * s, tableWidth * 0.15)
        let totalWidth = max(64 * s, tableWidth * 0.25)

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
                        .padding(.vertical, 8 * s)
                        .frame(minHeight: shopTap, alignment: .leading)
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
                    .frame(width: max(100 * s, 88), height: max(42 * s, shopTap))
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
    /// The plate's title band, cut from the top of the plate.
    private static let band = CGRect(x: 0, y: 0, width: 550, height: 46)
    /// The red close box painted on the band's corner, in the plate's pixels.
    private static let closeCentre = CGPoint(x: 498.5, y: 26)
    /// The plate's buttons, at their own pixels: BUY under the items screen,
    /// the four repair amounts and the total repair.
    private static let buyButton = CGRect(x: 101, y: 352, width: 102, height: 38)
    private static let repairButtons: [(rect: CGRect, dollars: Int)] = [
        (CGRect(x: 290, y: 183, width: 83, height: 47), 50),
        (CGRect(x: 403, y: 183, width: 83, height: 47), 100),
        (CGRect(x: 290, y: 251, width: 83, height: 47), 200),
        (CGRect(x: 403, y: 251, width: 83, height: 47), 500),
    ]
    private static let totalRepairButton = CGRect(x: 291, y: 320, width: 194, height: 47)

    var body: some View {
        ZStack {
            ShopMetalBackground()
            GeometryReader { geo in
                let fit = ShopFit(geo.size)
                let s = fit.s
                let px = fit.artScale(artSize: Self.artSize)
                let width = Self.artSize.width * px
                let bandHeight = Self.band.height * px

                VStack(spacing: 0) {
                    // The Emendation Station 3500 band across the top.
                    ZStack(alignment: .topLeading) {
                        if let image = PixelArtFactory.croppedImage(Self.art, Self.band) {
                            Image(uiImage: image)
                                .resizable()
                                .frame(width: width, height: bandHeight)
                        }
                        CloseBox(size: 34 * s, action: onClose)
                            .position(closePosition(Self.closeCentre, px: px, size: 34 * s,
                                                    in: CGSize(width: width, height: bandHeight)))
                    }
                    .frame(width: width, height: bandHeight)

                    // The panel's controls on the plate's metal, down to the
                    // bottom edge: the items on the left, the hull on the right.
                    HStack(alignment: .top, spacing: 12 * s) {
                        itemsColumn(px: px, s: s)
                        hullColumn(px: px, s: s)
                    }
                    .padding(.horizontal, 14 * s)
                    .padding(.top, 12 * s)
                    .padding(.bottom, 8 * s)
                    .frame(maxHeight: .infinity, alignment: .top)

                    if let message = model.statusMessage {
                        terminal(message, size: 17 * s, weight: .regular)
                            .padding(.horizontal, 14 * s)
                            .padding(.bottom, 10 * s)
                    }
                }
                .frame(width: width)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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

    /// The Items label, the tall items screen listing every consumable with
    /// its price and the BUY button under it, down the left of the panel.
    private func itemsColumn(px: CGFloat, s: CGFloat) -> some View {
        VStack(spacing: 8 * s) {
            Text("Items")
                .font(GameFont.font(.hud, size: 12 * s))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.6), radius: 1, x: 0, y: 1)
                .frame(maxWidth: .infinity, alignment: .center)
            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 4 * s) {
                    ForEach(ConsumableKind.allCases) { item in
                        Button {
                            selected = item
                        } label: {
                            HStack(spacing: 3 * s) {
                                terminal(item.displayName, size: 14 * s)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                terminal("$\(item.price.formatted())", size: 14 * s)
                            }
                            .padding(.vertical, 4 * s)
                            .frame(maxWidth: .infinity, minHeight: shopTap, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(selected == item ? terminalGreen.opacity(0.26) : Color.clear))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(8 * s)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(RoundedRectangle(cornerRadius: 10 * s, style: .continuous)
                .fill(Color.black.opacity(0.92)))
            .overlay(RoundedRectangle(cornerRadius: 10 * s, style: .continuous)
                .stroke(Color(white: 0.45), lineWidth: 2))

            artButton(Self.buyButton, px: px) {
                model.buy(selected)
            }
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }

    /// The Current Hull label, the hull gauge filled to the hull's level, the
    /// black hull box and the repair buttons at their own size, down the
    /// right of the panel.
    private func hullColumn(px: CGFloat, s: CGFloat) -> some View {
        VStack(spacing: 10 * s) {
            Text("Current Hull")
                .font(GameFont.font(.hud, size: 12 * s))
                .foregroundColor(.white)
                .shadow(color: .black.opacity(0.6), radius: 1, x: 0, y: 1)
                .frame(maxWidth: .infinity, alignment: .center)
            HullGaugeView(fraction: model.hullFraction)
                .frame(height: 26 * s)
            Text("\(Int(model.hull))/\(Int(model.maxHull)) hp")
                .font(GameFont.font(.terminal, size: 12 * s))
                .foregroundColor(terminalGreen)
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .frame(height: 28 * s)
                .background(RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .fill(Color.black.opacity(0.92)))
                .overlay(RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .stroke(Color(white: 0.45), lineWidth: 2))

            HStack(spacing: 0) {
                artButton(Self.repairButtons[0].rect, px: px) {
                    model.repairHull(dollars: Self.repairButtons[0].dollars)
                }
                Spacer(minLength: 0)
                artButton(Self.repairButtons[1].rect, px: px) {
                    model.repairHull(dollars: Self.repairButtons[1].dollars)
                }
            }
            HStack(spacing: 0) {
                artButton(Self.repairButtons[2].rect, px: px) {
                    model.repairHull(dollars: Self.repairButtons[2].dollars)
                }
                Spacer(minLength: 0)
                artButton(Self.repairButtons[3].rect, px: px) {
                    model.repairHull(dollars: Self.repairButtons[3].dollars)
                }
            }
            artButton(Self.totalRepairButton, px: px) {
                model.totalRepair()
            }
        }
        .frame(width: Self.totalRepairButton.width * px)
    }

    /// One of the plate's own buttons, at its own pixels, tappable.
    private func artButton(_ rect: CGRect, px: CGFloat,
                           action: @escaping () -> Void) -> some View {
        let width = rect.width * px
        let height = rect.height * px
        return Button(action: action) {
            Group {
                if let image = PixelArtFactory.croppedImage(Self.art, rect) {
                    Image(uiImage: image)
                        .resizable()
                        .interpolation(.none)
                        .frame(width: width, height: height)
                } else {
                    Color.clear.frame(width: width, height: height)
                }
            }
            .frame(width: max(width, shopTap), height: max(height, shopTap))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The original's hull gauge: a dark bar with metal caps and the green fill.
private struct HullGaugeView: View {
    let fraction: Double

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let cap = h * 0.5
            let tube = max(6, w - cap * 2)
            let fill = CGFloat(min(1, max(0, fraction)))

            ZStack {
                Capsule()
                    .fill(Color(red: 0.03, green: 0.03, blue: 0.03))
                    .frame(width: tube, height: h * 0.7)
                    .overlay(Capsule()
                        .stroke(Color(white: 0.45), lineWidth: 2)
                        .frame(width: tube, height: h * 0.7))
                Capsule()
                    .fill(terminalGreen)
                    .frame(width: max(h * 0.4, (tube - h * 0.4) * fill), height: h * 0.44)
                HStack(spacing: 0) {
                    Capsule().fill(Color(white: 0.52)).frame(width: cap, height: h)
                    Spacer(minLength: 0)
                    Capsule().fill(Color(white: 0.52)).frame(width: cap, height: h)
                }
            }
            .frame(width: w, height: h)
        }
    }
}

// MARK: - AutoBuy 2000

struct UpgradeShopPanel: View {
    @EnvironmentObject var model: GameViewModel
    let onClose: () -> Void
    @State private var category: UpgradeCategory? = nil
    @State private var selected: Int? = nil
    @State private var shown = false

    private static let art = "shop_upgrades"
    /// The plate's own size, in its pixels.
    private static let artSize = CGSize(width: 492, height: 390)
    /// The plate filling the screen: the band, logo, icon row and top frame,
    /// the dark window between them that gives way to fill the height, and the
    /// bottom rail with the window's rounded corners. The top and bottom bands
    /// keep their own proportions like the other panels' art.
    private static let topBand = CGRect(x: 0, y: 0, width: 492, height: 150)
    private static let middleBand = CGRect(x: 0, y: 150, width: 492, height: 182)
    private static let bottomBand = CGRect(x: 0, y: 332, width: 492, height: 58)
    /// The margins the window keeps inside the plate's frame, in plate pixels.
    private static let insets = EdgeInsets(top: 150, leading: 62, bottom: 58, trailing: 60)
    /// The plate's LCD window where the browsed category is written.
    private static let lcdWindow = CGRect(x: 65, y: 22, width: 121, height: 22)
    /// The plate's seven category icons, left to right.
    private static let categoryCrops: [CGRect] = [
        CGRect(x: 34, y: 58, width: 25, height: 24),
        CGRect(x: 60, y: 58, width: 25, height: 24),
        CGRect(x: 86, y: 58, width: 25, height: 24),
        CGRect(x: 113, y: 58, width: 25, height: 24),
        CGRect(x: 139, y: 58, width: 25, height: 24),
        CGRect(x: 165, y: 58, width: 25, height: 24),
        CGRect(x: 192, y: 58, width: 33, height: 24),
    ]
    /// The red close box painted on the plate's top corner.
    private static let closeCentre = CGPoint(x: 470, y: 22)

    var body: some View {
        ZStack {
            ShopMetalBackground()
            GeometryReader { geo in
                let fit = ShopFit(geo.size)
                let s = fit.s
                let px = fit.artScale(artSize: Self.artSize)
                let plateWidth = Self.artSize.width * px
                let plateHeight = geo.size.height
                let topHeight = Self.topBand.height * px
                let bottomHeight = Self.bottomBand.height * px
                let middleHeight = max(0, plateHeight - topHeight - bottomHeight)
                let insetTop = Self.insets.top * px
                let insetBottom = Self.insets.bottom * px
                let insetLeading = Self.insets.leading * px
                let insetTrailing = Self.insets.trailing * px
                let contentWidth = plateWidth - insetLeading - insetTrailing
                let contentHeight = max(0, plateHeight - insetTop - insetBottom)

                ZStack(alignment: .topLeading) {
                    if let top = PixelArtFactory.croppedImage(Self.art, Self.topBand) {
                        Image(uiImage: top)
                            .resizable()
                            .frame(width: plateWidth, height: topHeight)
                    }
                    if let middle = PixelArtFactory.croppedImage(Self.art, Self.middleBand) {
                        Image(uiImage: middle)
                            .resizable()
                            .frame(width: plateWidth, height: middleHeight)
                            .offset(y: topHeight)
                    }
                    if let bottom = PixelArtFactory.croppedImage(Self.art, Self.bottomBand) {
                        Image(uiImage: bottom)
                            .resizable()
                            .frame(width: plateWidth, height: bottomHeight)
                            .offset(y: topHeight + middleHeight)
                    }
                    // The LCD shows the category being browsed.
                    terminal(category?.displayName.uppercased() ?? " ", size: 13 * s)
                        .frame(width: Self.lcdWindow.width * px * 0.96,
                               height: Self.lcdWindow.height * px)
                        .position(x: Self.lcdWindow.midX * px, y: Self.lcdWindow.midY * px)

                    VStack(alignment: .leading, spacing: 10 * s) {
                        if let category {
                            categoryScreen(category, s)
                        } else {
                            welcomeScreen(s)
                        }
                    }
                    .frame(width: contentWidth, height: contentHeight, alignment: .topLeading)
                    .position(x: plateWidth / 2, y: insetTop + contentHeight / 2)

                    // The plate's own seven category icons stay as they are;
                    // clear buttons cover them so they can be tapped and the
                    // picked one is outlined in green.
                    ForEach(UpgradeCategory.allCases, id: \.self) { item in
                        let index = UpgradeCategory.allCases.firstIndex(of: item) ?? 0
                        let crop = Self.categoryCrops[min(index, Self.categoryCrops.count - 1)]
                        Button {
                            category = item
                            selected = nil
                        } label: {
                            RoundedRectangle(cornerRadius: 4 * s, style: .continuous)
                                .fill(Color.black.opacity(0.001))
                                .frame(width: crop.width * px, height: crop.height * px)
                                .overlay(
                                    RoundedRectangle(cornerRadius: 4 * s, style: .continuous)
                                        .stroke(terminalGreen.opacity(category == item ? 0.95 : 0.001),
                                                lineWidth: 2.5 * s)
                                )
                                .frame(width: crop.width * px,
                                       height: max(crop.height * px, shopTap))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .position(x: crop.midX * px, y: crop.midY * px)
                    }

                    CloseBox(size: 34 * s, action: onClose)
                        .position(closePosition(Self.closeCentre, px: px, size: 34 * s,
                                                in: CGSize(width: plateWidth, height: plateHeight)))
                }
                .frame(width: plateWidth, height: plateHeight)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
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
    }

    private func categoryScreen(_ category: UpgradeCategory, _ s: CGFloat) -> some View {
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
                            .frame(width: max(140 * s, 104), height: max(50 * s, shopTap))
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
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
