//
//  RootView.swift
//  Motherload
//
//  SwiftUI shell: the SpriteKit view with the HUD, touch controls, menu and
//  end-of-run overlays on top of it.
//

import SwiftUI
import SpriteKit

struct RootView: View {
    @StateObject private var model: GameViewModel
    @Environment(\.scenePhase) private var scenePhase
    private let scene: GameScene

    init() {
        let model = GameViewModel()
        _model = StateObject(wrappedValue: model)
        let scene = GameScene(model: model, size: CGSize(width: 390, height: 844))
        scene.scaleMode = .resizeFill
        self.scene = scene
    }

    var body: some View {
        ZStack {
            SpriteView(scene: scene)
                .ignoresSafeArea()

            VStack(spacing: 8) {
                HUDView()
                Spacer()
                if let building = model.nearBuilding, model.activeBuilding == nil {
                    Button {
                        model.activeBuilding = building
                    } label: {
                        Label("Enter \(building.displayName)", systemImage: building.symbolName)
                            .font(.system(size: 13, weight: .bold, design: .rounded))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(uiColor: building.tint))
                }
                HStack(alignment: .bottom) {
                    VirtualStick()
                    Spacer()
                    ConsumableBar()
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            if model.showingMenu {
                MenuView()
            }
            if let transmission = model.activeTransmission {
                TransmissionOverlay(message: transmission.message,
                                    speaker: transmission.speaker,
                                    picture: transmission.picture) {
                    model.dismissTransmission()
                }
            }
            if model.showingVictory {
                VictoryView()
            }
            if model.showingGameOver {
                GameOverView()
            }
        }
        .sheet(item: $model.activeBuilding) { kind in
            BuildingSheet(kind: kind)
        }
        .environmentObject(model)
        .preferredColorScheme(.dark)
        .statusBarHidden(true)
        .onChange(of: scenePhase) { phase in
            switch phase {
            case .background:
                model.saveProgress()
                AudioEngine.shared.handleBackgrounding()
            case .active:
                AudioEngine.shared.handleForegrounding()
            default:
                break
            }
        }
        .onAppear {
            updateMusic()
        }
        .onChange(of: model.activeBuilding?.rawValue) { _ in updateMusic() }
        .onChange(of: model.showingMenu) { _ in updateMusic() }
        .onChange(of: model.bossActive) { _ in updateMusic() }
        .onChange(of: model.showingVictory) { _ in updateMusic() }
        .onChange(of: model.showingGameOver) { _ in updateMusic() }
    }

    /// The original plays the mine music underground and the shop music while
    /// a shop is open, and falls quiet on the menu and the end-of-run cards.
    private func updateMusic() {
        if model.showingMenu || model.showingGameOver || model.showingVictory {
            AudioEngine.shared.setMusic(nil)
        } else if model.activeBuilding != nil {
            AudioEngine.shared.setMusic(.shop)
        } else if model.bossActive {
            AudioEngine.shared.setMusic(.boss)
        } else {
            AudioEngine.shared.setMusic(.level)
        }
    }
}

// MARK: - HUD

struct HUDView: View {
    @EnvironmentObject var model: GameViewModel

    var body: some View {
        VStack(spacing: 6) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("$" + model.money.formatted())
                        .font(.system(size: 17, weight: .heavy, design: .rounded))
                        .foregroundColor(.yellow)
                    Text("\(Int(model.depth)) ft")
                        .font(.system(size: 12, weight: .semibold, design: .monospaced))
                        .foregroundColor(Color.white.opacity(0.85))
                    Text("Max \(Int(model.maxDepth)) ft")
                        .font(.system(size: 10, weight: .medium, design: .monospaced))
                        .foregroundColor(Color.white.opacity(0.55))
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 6) {
                    HStack(spacing: 8) {
                        Button {
                            model.isMuted.toggle()
                        } label: {
                            Image(systemName: model.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                                .font(.system(size: 13, weight: .bold))
                                .foregroundColor(.white)
                                .padding(7)
                                .background(Circle().fill(Color.black.opacity(0.45)))
                        }
                        .buttonStyle(.plain)
                    }
                    GaugeBar(label: "FUEL", fraction: model.fuelFraction, tint: .cyan)
                    GaugeBar(label: "HULL", fraction: model.hullFraction, tint: .green)
                    GaugeBar(label: "CARGO", fraction: model.cargoCapacityFraction, tint: .orange)
                    CargoIcons()
                }
                .frame(width: 170)
            }

            if let message = model.statusMessage {
                Text(message)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.black.opacity(0.6)))
            }
        }
    }
}

/// The ore in the cargo bay, shown with the original game's ore icons.
struct CargoIcons: View {
    @EnvironmentObject var model: GameViewModel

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
        if !lines.isEmpty {
            HStack(spacing: 4) {
                ForEach(lines.prefix(4)) { line in
                    HStack(spacing: 1) {
                        if let icon = PixelArtFactory.bundledImage("cargo_\(line.ore.rawValue)") {
                            Image(uiImage: icon)
                                .resizable()
                                .scaledToFit()
                                .frame(width: 18, height: 18)
                        }
                        Text("\(line.count)")
                            .font(.system(size: 10, weight: .heavy, design: .monospaced))
                            .foregroundColor(.white)
                    }
                }
            }
        }
    }
}

struct GaugeBar: View {
    let label: String
    let fraction: Double
    let tint: Color
    var body: some View {
        HStack(spacing: 6) {
            Text(label)
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .foregroundColor(Color.white.opacity(0.85))
                .frame(width: 40, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(Color.black.opacity(0.45))
                    Capsule()
                        .fill(tint)
                        .frame(width: max(0, geo.size.width * CGFloat(fraction)))
                }
            }
            .frame(height: 8)
        }
    }
}

// MARK: - Touch controls

struct VirtualStick: View {
    @EnvironmentObject var model: GameViewModel
    @State private var knob: CGSize = .zero
    private let side: CGFloat = 150

    private var radius: CGFloat { side / 2 }

    var body: some View {
        ZStack {
            Circle().fill(Color.white.opacity(0.08))
            Circle().strokeBorder(Color.white.opacity(0.25), lineWidth: 2)
            Circle()
                .fill(Color.white.opacity(0.38))
                .frame(width: 58, height: 58)
                .offset(knob)
        }
        .frame(width: side, height: side)
        .contentShape(Circle())
        .gesture(
            DragGesture(minimumDistance: 0, coordinateSpace: .local)
                .onChanged { value in
                    let dx = value.location.x - radius
                    let dy = value.location.y - radius
                    let length = hypot(dx, dy)
                    let limit = radius - 29
                    let scale = length > limit ? limit / length : 1
                    knob = CGSize(width: dx * scale, height: dy * scale)
                    var vector = CGVector(dx: knob.width / limit, dy: -knob.height / limit)
                    if hypot(vector.dx, vector.dy) < 0.12 {
                        vector = .zero
                    }
                    model.input.direction = vector
                }
                .onEnded { _ in
                    knob = .zero
                    model.input.direction = .zero
                }
        )
    }
}

struct ConsumableBar: View {
    @EnvironmentObject var model: GameViewModel

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                ForEach(ConsumableKind.allCases.prefix(3)) { kind in
                    consumableButton(kind)
                }
            }
            HStack(spacing: 8) {
                ForEach(ConsumableKind.allCases.dropFirst(3)) { kind in
                    consumableButton(kind)
                }
            }
        }
    }

    private func consumableButton(_ kind: ConsumableKind) -> some View {
        let owned = model.count(kind)
        return Button {
            model.input.push(inputAction(for: kind))
        } label: {
            VStack(spacing: 2) {
                Image(systemName: kind.symbolName)
                    .font(.system(size: 15, weight: .bold))
                Text(kind.shortLabel)
                    .font(.system(size: 9, weight: .heavy, design: .monospaced))
                Text("\(owned)")
                    .font(.system(size: 10, weight: .bold, design: .rounded))
            }
            .foregroundColor(.white)
            .frame(width: 60, height: 60)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color(uiColor: kind.tint).opacity(owned > 0 ? 0.85 : 0.3))
            )
        }
        .buttonStyle(.plain)
    }

    private func inputAction(for kind: ConsumableKind) -> InputState.Action {
        switch kind {
        case .dynamite: return .dynamite
        case .plasticExplosive: return .plasticExplosive
        case .reserveFuel: return .reserveFuel
        case .hullRepair: return .hullRepair
        case .teleporter: return .teleporter
        case .quantumTeleporter: return .quantumTeleporter
        }
    }
}

// MARK: - Menus and end-of-run cards

struct OverlayCard<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()
            VStack(spacing: 14) {
                content
            }
            .padding(24)
            .frame(maxWidth: 340)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(white: 0.12))
            )
            .padding(28)
        }
    }
}

struct MenuView: View {
    @EnvironmentObject var model: GameViewModel

    var body: some View {
        OverlayCard {
            if let title = PixelArtFactory.bundledImage("menu_title") {
                Image(uiImage: title)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 250)
            } else {
                Text("MOTHERLOAD")
                    .font(.system(size: 36, weight: .black, design: .rounded))
                    .foregroundColor(.orange)
            }
            Text("Dig for ore on Mars. Every foot pays, and every foot burns.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundColor(Color.white.opacity(0.8))
            Button(model.hasSavedGame ? "Continue Digging" : "Start Digging") {
                model.beginGame()
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            if model.hasSavedGame {
                Button("New Game") {
                    model.startNewGame()
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
            Text("Progress saves automatically each time you reach the surface.")
                .font(.caption)
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)
        }
    }
}

struct GameOverView: View {
    @EnvironmentObject var model: GameViewModel

    var body: some View {
        OverlayCard {
            if let art = PixelArtFactory.bundledImage("death_screen_0") {
                Image(uiImage: art)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 220, maxHeight: 120)
            }
            Text("HULL BREACHED")
                .font(.system(size: 26, weight: .black, design: .rounded))
                .foregroundColor(.red)
            Text("Your pod was torn open and everything in the cargo bay is lost. A rescue crew patched the hull and dropped you back on the surface.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundColor(Color.white.opacity(0.85))
            Button("Return to Surface") {
                model.respawn(loseCargo: true)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
    }
}

struct VictoryView: View {
    @EnvironmentObject var model: GameViewModel

    var body: some View {
        OverlayCard {
            if let art = PixelArtFactory.bundledImage("win_screen") {
                Image(uiImage: art)
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 300, maxHeight: 160)
            }
            Text("NATAS' GUARDIAN IS DOWN")
                .font(.system(size: 22, weight: .black, design: .rounded))
                .foregroundColor(.yellow)
                .multilineTextAlignment(.center)
            Text("The deep hall is yours. A bounty of $\(Boss.bounty.formatted()) has been paid into your account.")
                .font(.subheadline)
                .multilineTextAlignment(.center)
                .foregroundColor(Color.white.opacity(0.85))
            Button("Back to Surface") {
                model.respawn(loseCargo: false)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
    }
}
