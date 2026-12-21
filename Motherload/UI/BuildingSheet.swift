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
        return max(10, Int(litres * 2))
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
        Section("Pod Components") {
            ForEach(UpgradeCategory.allCases) { category in
                let tier = model.tier(category)
                HStack(spacing: 12) {
                    if let picture = PixelArtFactory.bundledImage("upgrade_\(category.rawValue)_\(min(tier, category.maxTier))") {
                        Image(uiImage: picture)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 42, height: 42)
                            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
                    } else {
                        Image(systemName: category.symbolName)
                            .frame(width: 42)
                    }
                    VStack(alignment: .leading, spacing: 2) {
                        Text(category.name(forTier: tier))
                        Text("\(category.displayName) \(tier + 1) of \(category.maxTier + 1) · \(category.formattedValue(tier: tier))")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if tier < category.maxTier {
                        Button("$\(category.price(forTier: tier + 1))") {
                            model.buyUpgrade(category)
                        }
                        .buttonStyle(.bordered)
                    } else {
                        Text("MAX")
                            .font(.caption.bold())
                            .foregroundStyle(.green)
                    }
                }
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
