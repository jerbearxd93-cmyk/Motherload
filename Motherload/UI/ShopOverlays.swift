//
//  ShopOverlays.swift
//  Motherload
//
//  The four surface shops drawn on the original game's panels: the
//  Propellant Vendor 12000, the Mineral Processor 3000, the Emendation
//  Station 3500 and the AutoBuy 2000.
//

import SwiftUI

/// One of the original's shop panels. The art is drawn to fit the screen and
/// the controls are laid on it in fractions of its width and height.
private struct ShopPanel<Content: View>: View {
    private let art: String
    private let aspect: CGFloat
    private let content: (CGSize) -> Content
    @State private var shown = false

    init(art: String, aspect: CGFloat,
         @ViewBuilder content: @escaping (CGSize) -> Content) {
        self.art = art
        self.aspect = aspect
        self.content = content
    }

    var body: some View {
        GeometryReader { geo in
            let width = min(geo.size.width - 8, (geo.size.height - 8) * aspect)
            let height = width / aspect
            ZStack {
                Color.black.opacity(0.82)
                    .ignoresSafeArea()
                ZStack {
                    if let image = PixelArtFactory.bundledImage(art) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                    } else {
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .fill(Color(red: 0.20, green: 0.18, blue: 0.16))
                    }
                    content(CGSize(width: width, height: height))
                }
                .frame(width: width, height: height)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                .scaleEffect(shown ? 1 : 0.8)
                .opacity(shown ? 1 : 0)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .onAppear {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                shown = true
            }
        }
    }
}

private let terminalGreen = Color(red: 0.36, green: 0.95, blue: 0.40)

/// A green line of the panel's terminal text.
private func terminal(_ text: String, size: CGFloat) -> some View {
    Text(text)
        .font(.system(size: size, weight: .bold, design: .monospaced))
        .foregroundColor(terminalGreen)
}

/// A red price button of the original's panels.
private struct ShopButton: View {
    let title: String
    let size: CGSize
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: size.height * 0.46, weight: .heavy, design: .monospaced))
                .foregroundColor(.yellow)
                .frame(width: size.width, height: size.height)
                .background(
                    RoundedRectangle(cornerRadius: size.height * 0.22, style: .continuous)
                        .fill(Color(red: 0.34, green: 0.10, blue: 0.10).opacity(0.85))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: size.height * 0.22, style: .continuous)
                        .stroke(Color.black.opacity(0.7), lineWidth: 1.5)
                )
        }
        .buttonStyle(.plain)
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

/// The small red close button every panel carries in its top-right corner.
private struct CloseBox: View {
    let size: CGSize
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Color.clear
                .frame(width: size.width, height: size.height)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Propellant Vendor 12000

struct FuelShopPanel: View {
    @EnvironmentObject var model: GameViewModel
    let onClose: () -> Void

    var body: some View {
        ShopPanel(art: "shop_fuel", aspect: 492.0 / 396.0) { size in
            let w = size.width
            let h = size.height

            // The gauge and its number on the left.
            terminal("Current Fuel", size: w * 0.028)
                .position(x: w * 0.18, y: h * 0.165)
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Color.black.opacity(0.75))
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Color(red: 0.86, green: 0.62, blue: 0.20))
                    .frame(height: max(3, h * 0.42 * CGFloat(model.fuelFraction)))
            }
            .frame(width: w * 0.065, height: h * 0.42)
            .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous)
                .stroke(Color.black.opacity(0.8), lineWidth: 2))
            .position(x: w * 0.185, y: h * 0.45)
            terminal("\(Int(model.fuel)) L", size: w * 0.03)
                .position(x: w * 0.185, y: h * 0.845)

            ShopButton(title: "$5", size: CGSize(width: w * 0.19, height: h * 0.115)) {
                model.buyFuel(dollars: 5)
            }
            .position(x: w * 0.61, y: h * 0.33)
            ShopButton(title: "$10", size: CGSize(width: w * 0.19, height: h * 0.115)) {
                model.buyFuel(dollars: 10)
            }
            .position(x: w * 0.845, y: h * 0.33)
            ShopButton(title: "$25", size: CGSize(width: w * 0.19, height: h * 0.115)) {
                model.buyFuel(dollars: 25)
            }
            .position(x: w * 0.61, y: h * 0.535)
            ShopButton(title: "$50", size: CGSize(width: w * 0.19, height: h * 0.115)) {
                model.buyFuel(dollars: 50)
            }
            .position(x: w * 0.845, y: h * 0.535)
            ShopButton(title: "Fill Tank", size: CGSize(width: w * 0.42, height: h * 0.125)) {
                model.fillFuelTank()
            }
            .position(x: w * 0.725, y: h * 0.735)

            if let message = model.statusMessage {
                terminal(message, size: w * 0.028)
                    .position(x: w * 0.50, y: h * 0.95)
            }

            CloseBox(size: CGSize(width: w * 0.06, height: h * 0.075), action: onClose)
                .position(x: w * 0.957, y: h * 0.045)
        }
    }
}

// MARK: - Mineral Processor 3000

struct SellShopPanel: View {
    @EnvironmentObject var model: GameViewModel
    let onClose: () -> Void
    @State private var sold: Int? = nil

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
        ShopPanel(art: "shop_sell", aspect: 533.0 / 398.0) { size in
            let w = size.width
            let h = size.height

            VStack(alignment: .leading, spacing: h * 0.022) {
                ForEach(lines.prefix(8)) { line in
                    HStack(spacing: w * 0.02) {
                        if let icon = PixelArtFactory.bundledImage("cargo_\(line.ore.rawValue)") {
                            Image(uiImage: icon)
                                .resizable()
                                .scaledToFit()
                                .frame(width: w * 0.045, height: w * 0.045)
                        }
                        terminal(line.ore.displayName, size: w * 0.030)
                        Spacer()
                        terminal("\(line.count)  x  $\(line.ore.value)  =  $\((line.ore.value * line.count).formatted())",
                                 size: w * 0.030)
                    }
                }
                if lines.isEmpty {
                    terminal("The cargo bay is empty.", size: w * 0.030)
                }
            }
            .frame(width: w * 0.66, height: h * 0.50, alignment: .topLeading)
            .position(x: w * 0.50, y: h * 0.54)

            // The total and the original's [SELL ALL] line at the foot.
            terminal("$\(model.cargoValue().formatted())", size: w * 0.042)
                .frame(width: w * 0.66, alignment: .trailing)
                .position(x: w * 0.50, y: h * 0.875)

            Button {
                let total = model.sellCargo()
                if total > 0 { sold = total }
            } label: {
                Text("[SELL ALL]")
                    .font(.system(size: w * 0.036, weight: .heavy, design: .monospaced))
                    .foregroundColor(terminalGreen.opacity(model.cargoValue() > 0 ? 1 : 0.4))
            }
            .buttonStyle(.plain)
            .disabled(model.cargoValue() == 0)
            .position(x: w * 0.38, y: h * 0.88)

            // "Sold all minerals for $480" with the original's OK.
            if let total = sold {
                ZStack {
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(Color(red: 0.10, green: 0.13, blue: 0.10))
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Color(red: 0.45, green: 0.45, blue: 0.40), lineWidth: 2)
                    VStack(spacing: h * 0.02) {
                        terminal("Sold all\nminerals for\n$\(total)", size: w * 0.030)
                            .multilineTextAlignment(.center)
                        Button {
                            sold = nil
                        } label: {
                            Text("OK")
                                .font(.system(size: w * 0.030, weight: .heavy, design: .monospaced))
                                .foregroundColor(.yellow)
                                .frame(width: w * 0.16, height: h * 0.075)
                                .background(RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(Color(red: 0.34, green: 0.12, blue: 0.12)))
                                .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .stroke(Color.black.opacity(0.7), lineWidth: 1.5))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(width: w * 0.28, height: h * 0.36)
                .position(x: w * 0.50, y: h * 0.52)
            }

            CloseBox(size: CGSize(width: w * 0.055, height: h * 0.075), action: onClose)
                .position(x: w * 0.963, y: h * 0.045)
        }
    }
}

// MARK: - Emendation Station 3500

struct JunkShopPanel: View {
    @EnvironmentObject var model: GameViewModel
    let onClose: () -> Void
    @State private var selected: ConsumableKind = .dynamite

    var body: some View {
        ShopPanel(art: "shop_items", aspect: 550.0 / 400.0) { size in
            let w = size.width
            let h = size.height

            // The items list in the black box on the left.
            VStack(alignment: .leading, spacing: h * 0.02) {
                ForEach(ConsumableKind.allCases) { item in
                    Button {
                        selected = item
                    } label: {
                        HStack(spacing: w * 0.015) {
                            Image(systemName: item.symbolName)
                                .font(.system(size: w * 0.036, weight: .bold))
                                .foregroundColor(Color(uiColor: item.tint))
                                .frame(width: w * 0.05)
                            terminal(item.displayName, size: w * 0.026)
                            Spacer()
                            terminal("×\(model.count(item))", size: w * 0.026)
                        }
                        .padding(.horizontal, w * 0.012)
                        .padding(.vertical, h * 0.008)
                        .background(
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(selected == item
                                    ? terminalGreen.opacity(0.30)
                                    : Color.clear)
                        )
                    }
                    .buttonStyle(.plain)
                }
                Spacer()
                terminal("\(selected.displayName) · $\(selected.price)", size: w * 0.028)
            }
            .frame(width: w * 0.36, height: h * 0.55)
            .position(x: w * 0.28, y: h * 0.47)

            // BUY, under the list.
            Button {
                model.buy(selected)
            } label: {
                Text("BUY")
                    .font(.system(size: w * 0.03, weight: .heavy, design: .monospaced))
                    .foregroundColor(.yellow)
                    .frame(width: w * 0.12, height: h * 0.06)
                    .background(RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(Color(red: 0.16, green: 0.42, blue: 0.20).opacity(0.9)))
                    .overlay(RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(Color.black.opacity(0.7), lineWidth: 1.5))
            }
            .buttonStyle(.plain)
            .position(x: w * 0.315, y: h * 0.925)

            // The current hull gauge and its number at the right.
            terminal("\(Int(model.hull)) / \(Int(model.maxHull)) hp", size: w * 0.028)
                .position(x: w * 0.70, y: h * 0.355)
            ZStack(alignment: .leading) {
                Capsule().fill(Color.black.opacity(0.75))
                Capsule()
                    .fill(Color(red: 0.36, green: 0.95, blue: 0.40))
                    .frame(width: max(2, w * 0.30 * CGFloat(model.hullFraction)))
            }
            .frame(width: w * 0.30, height: h * 0.04)
            .overlay(Capsule().stroke(Color.black.opacity(0.8), lineWidth: 1.5))
            .position(x: w * 0.70, y: h * 0.26)

            // Repairs: $50, $100, $200, $500 and the total.
            ShopButton(title: "$50", size: CGSize(width: w * 0.13, height: h * 0.10)) {
                model.repairHull(dollars: 50)
            }
            .position(x: w * 0.60, y: h * 0.50)
            ShopButton(title: "$100", size: CGSize(width: w * 0.13, height: h * 0.10)) {
                model.repairHull(dollars: 100)
            }
            .position(x: w * 0.81, y: h * 0.50)
            ShopButton(title: "$200", size: CGSize(width: w * 0.13, height: h * 0.10)) {
                model.repairHull(dollars: 200)
            }
            .position(x: w * 0.60, y: h * 0.645)
            ShopButton(title: "$500", size: CGSize(width: w * 0.13, height: h * 0.10)) {
                model.repairHull(dollars: 500)
            }
            .position(x: w * 0.81, y: h * 0.645)
            ShopButton(title: "Total Repair", size: CGSize(width: w * 0.36, height: h * 0.11)) {
                model.totalRepair()
            }
            .position(x: w * 0.70, y: h * 0.83)

            if let message = model.statusMessage {
                terminal(message, size: w * 0.024)
                    .position(x: w * 0.50, y: h * 0.86)
            }

            CloseBox(size: CGSize(width: w * 0.055, height: h * 0.07), action: onClose)
                .position(x: w * 0.963, y: h * 0.045)
        }
    }
}

// MARK: - AutoBuy 2000

struct UpgradeShopPanel: View {
    @EnvironmentObject var model: GameViewModel
    let onClose: () -> Void
    @State private var category: UpgradeCategory = .drill
    @State private var selected: Int? = nil

    var body: some View {
        ShopPanel(art: "shop_upgrades", aspect: 492.0 / 390.0) { size in
            let w = size.width
            let h = size.height
            let fitted = model.tier(category)

            // The category's name in the little screen at the top left.
            terminal(category.displayName.uppercased(), size: w * 0.028)
                .position(x: w * 0.266, y: h * 0.082)

            // The panel's category buttons, one tap each.
            ForEach(UpgradeCategory.allCases, id: \.self) { item in
                let index = UpgradeCategory.allCases.firstIndex(of: item) ?? 0
                Button {
                    category = item
                    selected = nil
                } label: {
                    Color.clear
                        .frame(width: w * 0.052, height: h * 0.065)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .position(x: w * (0.086 + CGFloat(index) * 0.055), y: h * 0.18)
            }

            // The terminal text on the screen.
            Group {
                if let option = selected {
                    VStack(alignment: .leading, spacing: h * 0.02) {
                        terminal(category.name(forTier: option), size: w * 0.042)
                        terminal(category.formattedValue(tier: option), size: w * 0.036)
                        terminal("Price: $\(category.price(forTier: option).formatted())",
                                 size: w * 0.036)
                        Spacer()
                        ShopButton(title: "PURCHASE",
                                    size: CGSize(width: w * 0.24, height: h * 0.085)) {
                            model.buyUpgrade(category, to: option)
                        }
                    }
                    .frame(width: w * 0.50, height: h * 0.52)
                    .position(x: w * 0.73, y: h * 0.55)

                    // Current part on the left.
                    VStack(alignment: .leading, spacing: h * 0.012) {
                        terminal("CURRENT:", size: w * 0.028)
                        if let picture = PixelArtFactory.bundledImage(
                            "upgrade_\(category.rawValue)_\(min(fitted, category.maxTier))") {
                            Image(uiImage: picture)
                                .resizable()
                                .scaledToFit()
                                .frame(width: w * 0.11, height: w * 0.11)
                        }
                        terminal(category.name(forTier: fitted), size: w * 0.028)
                        Rectangle()
                            .fill(terminalGreen.opacity(0.8))
                            .frame(width: w * 0.16, height: 1)
                    }
                    .frame(width: w * 0.26, height: h * 0.48, alignment: .topLeading)
                    .position(x: w * 0.22, y: h * 0.48)
                } else {
                    VStack(alignment: .leading, spacing: h * 0.02) {
                        terminal("Welcome to the upgrades shop!", size: w * 0.036)
                        terminal("If you're looking to enhance your digging machine, you've come to the right place! You can browse the different upgrade categories using the buttons above.",
                                 size: w * 0.032)
                    }
                    .frame(width: w * 0.72, height: h * 0.40, alignment: .topLeading)
                    .position(x: w * 0.48, y: h * 0.52)

                    // The parts this category can still fit, two rows of three.
                    VStack(alignment: .leading, spacing: h * 0.012) {
                        terminal("AVAILABLE UPGRADES:", size: w * 0.028)
                        ForEach(0..<2, id: \.self) { row in
                            HStack(spacing: w * 0.02) {
                                ForEach(0..<3, id: \.self) { col in
                                    let option = fitted + 1 + row * 3 + col
                                    if option <= category.maxTier {
                                        Button {
                                            selected = option
                                        } label: {
                                            if let picture = PixelArtFactory.bundledImage(
                                                "upgrade_\(category.rawValue)_\(option)") {
                                                Image(uiImage: picture)
                                                    .resizable()
                                                    .scaledToFit()
                                                    .frame(width: w * 0.12, height: h * 0.14)
                                                    .overlay(RoundedRectangle(cornerRadius: 3)
                                                        .stroke(terminalGreen.opacity(0.5),
                                                                style: StrokeStyle(lineWidth: 1,
                                                                                   dash: [3, 3])))
                                            } else {
                                                RoundedRectangle(cornerRadius: 3)
                                                    .stroke(terminalGreen.opacity(0.5),
                                                            style: StrokeStyle(lineWidth: 1,
                                                                               dash: [3, 3]))
                                                    .frame(width: w * 0.12, height: h * 0.14)
                                            }
                                        }
                                        .buttonStyle(.plain)
                                    }
                                }
                            }
                        }
                    }
                    .frame(width: w * 0.44, height: h * 0.46, alignment: .topLeading)
                    .position(x: w * 0.72, y: h * 0.66)
                }
            }

            if let message = model.statusMessage {
                terminal(message, size: w * 0.026)
                    .position(x: w * 0.50, y: h * 0.92)
            }

            CloseBox(size: CGSize(width: w * 0.05, height: h * 0.06), action: onClose)
                .position(x: w * 0.957, y: h * 0.049)
        }
    }
}
