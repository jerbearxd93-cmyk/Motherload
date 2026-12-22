//
//  MineMapView.swift
//  Motherload
//
//  The map card: the whole mine as a coarse block grid, with the tunnels the
//  miner has dug, the ores, the guardian's hall and the pod.
//

import SwiftUI

struct MineMapView: View {
    @EnvironmentObject var model: GameViewModel
    @State private var shown = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()
                .opacity(shown ? 1 : 0)

            VStack(spacing: 10) {
                HStack(alignment: .center) {
                    Text("MAP")
                        .font(GameFont.font(.heading, size: 18))
                        .foregroundColor(.yellow)
                    Spacer()
                    Button {
                        withAnimation(.easeOut(duration: 0.18)) {
                            model.showingMap = false
                        }
                    } label: {
                        Text("CLOSE")
                            .font(GameFont.font(.hud, size: 12, weight: .semibold))
                            .foregroundColor(Color(red: 0.36, green: 0.95, blue: 0.40))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(Color.white.opacity(0.08))
                            )
                    }
                    .buttonStyle(.plain)
                }

                MineMapWindow(world: model.world,
                              podColumn: model.podColumn,
                              podRow: model.podRow)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                Text("DEPTH \(Int(model.depth).formatted()) FT")
                    .font(GameFont.font(.hud, size: 10))
                    .foregroundColor(Color.white.opacity(0.75))
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(white: 0.12))
            )
            .padding(10)
            .scaleEffect(shown ? 1 : 0.94)
            .opacity(shown ? 1 : 0)
        }
        .onAppear {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                shown = true
            }
        }
    }
}

/// The map's colours: solid fills only, the tunnels dark brown and the
/// untouched dirt a shade lighter, so where the miner has been reads at once.
private enum MapPalette {
    static let tunnel = Color(red: 0.17, green: 0.11, blue: 0.07)
    static let dirt = Color(red: 0.38, green: 0.27, blue: 0.16)
    static let hardRock = Color(red: 0.46, green: 0.46, blue: 0.48)
    static let lava = Color(red: 0.96, green: 0.47, blue: 0.10)
    static let gas = Color(red: 0.28, green: 0.82, blue: 0.32)
    static let hall = Color(red: 0.34, green: 0.12, blue: 0.50)
    static let pod = Color(red: 1.00, green: 0.94, blue: 0.22)
}

/// The near-black window holding the whole mine as an 18 by 120 block grid.
private struct MineMapWindow: View {
    let world: MineWorld?
    let podColumn: Int
    let podRow: Int

    /// Each map block stands for two tiles across and five rows deep, so the
    /// 36 by 600 mine fits in eighteen by a hundred and twenty blocks.
    private static let blockCols = 18
    private static let blockRows = 120
    private static let colsPerBlock = World.cols / blockCols
    private static let rowsPerBlock = World.rows / blockRows

    var body: some View {
        GeometryReader { geo in
            Canvas { context, size in
                let window = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: 8)
                context.fill(window, with: .color(Color(red: 0.03, green: 0.03, blue: 0.04)))
                context.clip(to: window)
                guard let world else { return }

                let block = min(size.width / CGFloat(Self.blockCols),
                                size.height / CGFloat(Self.blockRows))
                guard block > 0 else { return }
                let gridWidth = block * CGFloat(Self.blockCols)
                let gridHeight = block * CGFloat(Self.blockRows)
                let originX = (size.width - gridWidth) / 2
                let originY = (size.height - gridHeight) / 2

                for row in 0..<Self.blockRows {
                    for col in 0..<Self.blockCols {
                        let rect = CGRect(x: originX + CGFloat(col) * block,
                                          y: originY + CGFloat(row) * block,
                                          width: block + 0.35, height: block + 0.35)
                        context.fill(Path(rect),
                                     with: .color(Self.blockColor(world, col: col, row: row)))
                    }
                }

                // The pod: a bright yellow square over its block.
                let mapCol = min(Self.blockCols - 1, max(0, podColumn / Self.colsPerBlock))
                let mapRow = min(Self.blockRows - 1, max(0, podRow / Self.rowsPerBlock))
                let podRect = CGRect(x: originX + CGFloat(mapCol) * block,
                                     y: originY + CGFloat(mapRow) * block,
                                     width: block + 0.35, height: block + 0.35)
                context.fill(Path(podRect), with: .color(MapPalette.pod))
            }
        }
    }

    /// What one block of the map shows: the hall in purple, an ore in its own
    /// colour, then gas, lava, hard rock, untouched dirt, and the tunnels the
    /// miner has opened in dark brown when the block holds nothing else.
    private static func blockColor(_ world: MineWorld, col: Int, row: Int) -> Color {
        var ore: OreKind?
        var gas = false
        var lava = false
        var hard = false
        var dirt = false
        var hallRows = 0

        for r in 0..<rowsPerBlock {
            let tileRow = row * rowsPerBlock + r
            if tileRow >= Boss.chamberRow && tileRow < Boss.chamberRow + Boss.chamberHeightRows {
                hallRows += 1
            }
            for c in 0..<colsPerBlock {
                let tile = world.tile(col: col * colsPerBlock + c, row: tileRow)
                if let found = tile.ore, found.value > (ore?.value ?? -1) {
                    ore = found
                }
                switch tile.kind {
                case .gas: gas = true
                case .lava: lava = true
                case .hardRock, .boulder, .bedrock: hard = true
                case .dirt: dirt = true
                default: break
                }
            }
        }

        if hallRows >= rowsPerBlock / 2 { return MapPalette.hall }
        if let ore { return Color(uiColor: ore.color) }
        if gas { return MapPalette.gas }
        if lava { return MapPalette.lava }
        if hard { return MapPalette.hardRock }
        if dirt { return MapPalette.dirt }
        return MapPalette.tunnel
    }
}
