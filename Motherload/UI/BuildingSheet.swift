//
//  BuildingSheet.swift
//  Motherload
//
//  Surface services: refuel, sell ore, repair and buy consumables, upgrade the pod.
//

import SwiftUI

struct BuildingSheet: View {
    let kind: BuildingKind

    @EnvironmentObject private var model: GameViewModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    infoRow("Cash", "$" + model.money.formatted())
                    infoRow("Cargo", "\(model.cargoWeight) / \(model.cargoCapacity) lbs")
                }
                sections
                if let message = model.statusMessage {
                    Section {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle(kind.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var sections: some View {
        switch kind {
        case .fuelStation:
            fuelSection
        case .mineralProcessor:
            processorSection
        case .junkShop:
            junkSection
        case .upgradeShop:
            upgradeSection
        }
    }

    // MARK: - Fuel Station

    private var fuelSection: some View {
        Section("Refuel") {
            infoRow("Fuel", "\(Int(model.fuel)) / \(Int(model.maxFuel)) L")
            Button("Top up the tank · $\(fuelCost(fraction: 1))") {
                model.buyFuel(fraction: 1)
            }
            .disabled(model.fuel >= model.maxFuel - 0.5)
            Button("Half tank · $\(fuelCost(fraction: 0.5))") {
                model.buyFuel(fraction: 0.5)
            }
            .disabled(model.fuel >= model.maxFuel - 0.5)
        }
    }

    private func fuelCost(fraction: Double) -> Int {
        let litres = min(max(0, model.maxFuel - model.fuel), model.maxFuel * fraction)
        // The original fuel station sells its fuel at one dollar per litre,
        // a part-litre rounding up to the whole dollar, as the purchase charges.
        return max(1, Int(litres.rounded(.up)))
    }

    // MARK: - Mineral Processor

    private var processorSection: some View {
        Section("Sell Cargo") {
            ForEach(OreKind.allCases) { ore in
                let count = model.save.cargo[ore.rawValue] ?? 0
                if count > 0 {
                    infoRow(ore.displayName, "\(count) × $\(ore.value.formatted())")
                }
            }
            infoRow("Total", "$" + model.cargoValue().formatted())
            Button("Sell everything") {
                model.sellCargo()
            }
            .disabled(model.cargoValue() == 0)
        }
    }

    // MARK: - Junk Shop

    private var junkSection: some View {
        Group {
            Section("Hull") {
                infoRow("Hull", "\(Int(model.hull)) / \(Int(model.maxHull))")
                Button("Repair hull · $\(repairCost)") {
                    model.repairHull()
                }
                .disabled(model.hull >= model.maxHull - 0.5)
            }
            Section("Consumables") {
                ForEach(ConsumableKind.allCases) { item in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.displayName)
                            Text(item.detail)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("×\(model.count(item))")
                            .foregroundStyle(.secondary)
                        Button("$\(item.price)") {
                            model.buy(item)
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }
        }
    }

    private var repairCost: Int {
        // The junk shop charges 15 dollars for each point of hull, as the original does.
        max(15, Int(((model.maxHull - model.hull) * 15).rounded(.up)))
    }

    // MARK: - Upgrade Shop

    private var upgradeSection: some View {
        ForEach(UpgradeCategory.allCases) { category in
            let tier = model.tier(category)
            Section {
                // The part already on the pod.
                HStack(spacing: 12) {
                    if let picture = PixelArtFactory.bundledImage("upgrade_\(category.rawValue)_\(min(tier, category.maxTier))") {
                        Image(uiImage: picture)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 44, height: 44)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    } else {
                        Image(systemName: category.symbolName)
                            .frame(width: 44)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(category.name(forTier: tier))
                            .font(.headline)
                        Text("Fitted · \(category.formattedValue(tier: tier))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if tier >= category.maxTier {
                        Text("MAX")
                            .font(.caption.bold())
                            .foregroundStyle(.green)
                    }
                }
                // Every better part the shop can fit, as the original lists
                // its potential upgrades.
                if tier < category.maxTier {
                    ForEach((tier + 1)...category.maxTier, id: \.self) { option in
                        HStack(spacing: 12) {
                            if let picture = PixelArtFactory.bundledImage("upgrade_\(category.rawValue)_\(min(option, category.maxTier))") {
                                Image(uiImage: picture)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 36, height: 36)
                                    .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                            } else {
                                Image(systemName: category.symbolName)
                                    .frame(width: 36)
                            }
                            VStack(alignment: .leading, spacing: 2) {
                                Text(category.name(forTier: option))
                                Text(category.formattedValue(tier: option))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("$\(category.price(forTier: option).formatted())") {
                                model.buyUpgrade(category, to: option)
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                }
            } header: {
                Text(category.displayName.uppercased())
            }
        }
    }

    // MARK: - Helpers

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(value)
                .foregroundStyle(.secondary)
        }
    }
}
