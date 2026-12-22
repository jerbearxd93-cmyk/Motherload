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

            if !model.showingIntro {
                VStack(spacing: 8) {
                    HUDView()
                    Spacer()
                    if let building = model.nearBuilding, model.activeBuilding == nil {
                        Button {
                            model.activeBuilding = building
                        } label: {
                            Label("Enter \(building.displayName)", systemImage: building.symbolName)
                                .font(GameFont.font(.hud, size: 13))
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
            }

            if model.showingIntro {
                IntroIris()
            }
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
            if let bonus = model.bonusPopup {
                VStack {
                    Spacer()
                    BonusPopup(text: bonus)
                    Spacer()
                    Spacer()
                }
                .allowsHitTesting(false)
            }
            if model.showingVictory {
                VictoryView()
            }
            if model.showingGameOver {
                GameOverView()
            }
            if model.showingInventory {
                InventoryView()
                    .transition(.asymmetric(insertion: .identity, removal: .opacity))
            }
            if model.showingHelp {
                HelpView()
                    .transition(.asymmetric(insertion: .identity, removal: .opacity))
            }
            if model.showingOptions {
                OptionsView()
                    .transition(.asymmetric(insertion: .identity, removal: .opacity))
            }
            if model.showingPause {
                PauseView()
                    .transition(.asymmetric(insertion: .identity, removal: .opacity))
            }
        }
        .fullScreenCover(item: $model.activeBuilding) { kind in
            ShopOverlay(kind: kind) {
                model.activeBuilding = nil
            }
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
                model.pauseRun()
            default:
                break
            }
        }
        .onAppear {
            updateMusic()
        }
        .onChange(of: model.activeBuilding?.rawValue) { _ in updateMusic() }
        .onChange(of: model.activeTransmission?.id) { _ in updateMusic() }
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
        // The intercom and the shop panels lower the music while they cover
        // the mine, so their sounds read clearly over it.
        AudioEngine.shared.duckMusic(model.activeTransmission != nil
            || model.activeBuilding != nil)
    }
}

// MARK: - Bonus popup

/// Mr. Natas's bonus pops over the mine the way the original's popup does:
/// the yellow text springs out and drifts up while the wired money lands in
/// the account.
struct BonusPopup: View {
    let text: String
    @State private var popped = false

    var body: some View {
        Text(text)
            .multilineTextAlignment(.center)
            .font(GameFont.font(.hud, size: 22, weight: .bold))
            .foregroundColor(.yellow)
            .shadow(color: .black.opacity(0.85), radius: 2, x: 0, y: 2)
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.black.opacity(0.45))
            )
            .scaleEffect(popped ? 1 : 0.55)
            .opacity(popped ? 1 : 0)
            .offset(y: popped ? -18 : 22)
            .onAppear {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.62)) { popped = true }
            }
    }
}

// MARK: - HUD

struct HUDView: View {
    @EnvironmentObject var model: GameViewModel

    var body: some View {
        VStack(spacing: 6) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        TankMeter(label: "Hull", fraction: model.hullFraction,
                                  value: Int(model.hull),
                                  tint: Color(red: 0.93, green: 0.22, blue: 0.26))
                        TankMeter(label: "Fuel", fraction: model.fuelFraction,
                                  value: Int(model.fuel),
                                  tint: Color(red: 0.86, green: 0.66, blue: 0.22),
                                  levelMarks: true,
                                  blinking: model.fuelFraction < 0.15 && !model.isAtSurface)
                        Text(model.save.totalEarned.formatted())
                            .font(GameFont.font(.hud, size: 14))
                            .foregroundColor(.yellow)
                            .shadow(color: .black.opacity(0.6), radius: 1, x: 0, y: 1)
                    }
                    Text("\(Int(model.depth)) ft.")
                        .font(GameFont.font(.hud, size: 12))
                        .foregroundColor(.white)
                        .shadow(color: .black.opacity(0.6), radius: 1, x: 0, y: 1)
                    GaugeBar(label: "CARGO", fraction: model.cargoCapacityFraction, tint: .orange)
                        .frame(width: 140)
                    CargoIcons()
                }
                Spacer()
                Text("$" + model.money.formatted())
                    .font(GameFont.font(.hud, size: 19))
                    .foregroundColor(.yellow)
                    .shadow(color: .black.opacity(0.6), radius: 1, x: 0, y: 1)
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    HStack(spacing: 6) {
                        Button {
                            model.showingInventory = true
                        } label: {
                            HudIcon("INV", systemImage: "shippingbox.fill")
                        }
                        .buttonStyle(.plain)
                        Button {
                            model.showingHelp = true
                        } label: {
                            HudIcon("HELP", systemImage: "questionmark.circle.fill")
                        }
                        .buttonStyle(.plain)
                        Button {
                            model.showingOptions = true
                        } label: {
                            HudIcon("OPTIONS", systemImage: "gearshape.fill")
                        }
                        .buttonStyle(.plain)
                    }
                    if model.isAtSurface {
                        Text("MORE SHOPS >>")
                            .font(GameFont.font(.hud, size: 9))
                            .foregroundColor(Color(red: 0.2, green: 0.55, blue: 0.2))
                    }
                }
            }

            if model.isAtSurface && model.activeBuilding == nil && model.statusMessage == nil {
                Text("SAVE GAME")
                    .font(GameFont.font(.hud, size: 12))
                    .foregroundColor(Color(red: 0.36, green: 0.95, blue: 0.40))
            }

            if let message = model.statusMessage {
                Text(message)
                    .font(GameFont.font(.hud, size: 12, weight: .semibold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(Color.black.opacity(0.6)))
            }
        }
    }
}

/// The original's Hull and Fuel tanks in the top-left corner: a tube that fills
/// up with the value and the number written beside it.
struct TankMeter: View {
    let label: String
    let fraction: Double
    let value: Int
    let tint: Color
    /// The original marks the fuel tank with an F at the top and an E at the
    /// bottom, so how much is left reads at a glance.
    var levelMarks: Bool = false
    /// True while the tank warns that it is low: it pulses dim and bright.
    var blinking: Bool = false
    @State private var dimmed = false

    var body: some View {
        VStack(spacing: 1) {
            ZStack(alignment: .bottom) {
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.black.opacity(0.45))
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(tint)
                    .frame(height: max(3, CGFloat(max(0, min(1, fraction))) * 30))
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(Color.white.opacity(0.5), lineWidth: 1)
            }
            .frame(width: 22, height: 34)
            .overlay(alignment: .leading) {
                if levelMarks {
                    VStack(spacing: 0) {
                        Text("F")
                        Spacer(minLength: 0)
                        Text("E")
                    }
                    .font(GameFont.font(.hud, size: 8))
                    .foregroundColor(.white)
                    .shadow(color: .black.opacity(0.8), radius: 1, x: 0, y: 1)
                    .padding(.leading, 4)
                    .padding(.vertical, 3)
                }
            }
            .opacity(blinking && dimmed ? 0.35 : 1)
            .overlay(alignment: .topTrailing) {
                Text("\(value)")
                    .font(GameFont.font(.hud, size: 9))
                    .foregroundColor(.white)
                    .offset(x: 15, y: -1)
            }
            Text(label)
                .font(GameFont.font(.hud, size: 8))
                .foregroundColor(.white)
        }
        .onAppear { startPulseIfNeeded() }
        .onChange(of: blinking) { _ in
            if blinking {
                startPulseIfNeeded()
            } else {
                withAnimation(.easeInOut(duration: 0.12)) {
                    dimmed = false
                }
            }
        }
    }

    /// Pulses the tank dim and bright twice a second while it is warning.
    private func startPulseIfNeeded() {
        guard blinking else { return }
        withAnimation(.easeInOut(duration: 0.25).repeatForever(autoreverses: true)) {
            dimmed = true
        }
    }
}

/// A green icon button in the top-right corner, like the original's.
struct HudIcon: View {
    private let title: String
    private let systemImage: String

    init(_ title: String, systemImage: String) {
        self.title = title
        self.systemImage = systemImage
    }

    var body: some View {
        VStack(spacing: 1) {
            Image(systemName: systemImage)
                .font(.system(size: 14, weight: .bold))
            Text(title)
                .font(GameFont.font(.hud, size: 7))
                .lineLimit(1)
        }
        .foregroundColor(.white)
        .frame(width: 44, height: 38)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(red: 0.25, green: 0.62, blue: 0.28).opacity(0.88))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(Color.black.opacity(0.55), lineWidth: 1)
        )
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
                            .font(GameFont.font(.hud, size: 10))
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
                .font(GameFont.font(.hud, size: 9))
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
                    .font(GameFont.font(.hud, size: 9))
                Text("\(owned)")
                    .font(GameFont.font(.hud, size: 10, weight: .bold))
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
    /// The inventory, help and options screens spring and fade in like the
    /// shop panels; the end-of-run cards come up as they are.
    private let springsIn: Bool
    @State private var shown = false

    init(springsIn: Bool = false, @ViewBuilder content: () -> Content) {
        self.springsIn = springsIn
        self.content = content()
    }

    var body: some View {
        ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()
                .opacity(springsIn && !shown ? 0 : 1)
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
            .scaleEffect(springsIn && !shown ? 0.9 : 1)
            .opacity(springsIn && !shown ? 0 : 1)
        }
        .onAppear {
            guard springsIn else { return }
            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                shown = true
            }
        }
    }
}

struct MenuView: View {
    @EnvironmentObject var model: GameViewModel
    @State private var selection = 0

    var body: some View {
        GeometryReader { geo in
            let monitorWidth = min(geo.size.width * 0.66, 280)
            let monitorHeight = monitorWidth * 142 / 215
            ZStack {
                Color.black
                StarField()

                if let art = PixelArtFactory.bundledImage("menu_bg") {
                    // The original's title art: the Motherload logo over the pod.
                    Image(uiImage: art)
                        .resizable()
                        .scaledToFit()
                        .frame(width: geo.size.width)
                        .frame(width: geo.size.width, height: geo.size.height,
                               alignment: .top)
                        .padding(.top, geo.size.height * 0.02)
                } else {
                    Text("MOTHERLOAD")
                        .font(GameFont.font(.heading, size: 40))
                        .foregroundColor(.orange)
                        .padding(.top, 70)
                        .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                }

                // The original's CRT monitor sits over the pod on the left, with
                // the picked line lit by a green bar.
                ZStack(alignment: .leading) {
                    if let monitor = PixelArtFactory.bundledImage("menu_title") {
                        Image(uiImage: monitor)
                            .resizable()
                            .scaledToFit()
                            .frame(width: monitorWidth, height: monitorHeight)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        MenuChoice("NEW GAME", selected: selection == 0) {
                            choose(0) { model.startNewGame() }
                        }
                        MenuChoice("LOAD GAME", selected: selection == 1,
                                    dimmed: !model.hasSavedGame) {
                            choose(1) { model.beginGame() }
                        }
                        MenuChoice("INSTRUCTIONS", selected: selection == 2) {
                            choose(2) { model.showingHelp = true }
                        }
                    }
                    .padding(.leading, monitorWidth * 0.14)
                }
                .frame(width: monitorWidth, height: monitorHeight)
                .position(x: geo.size.width * 0.425, y: geo.size.height * 0.40)

                VStack(alignment: .trailing, spacing: 3) {
                    Text(version)
                    if model.hasSavedGame {
                        Text("BEST: \(Int(model.save.maxDepth).formatted()) FT · $\(model.save.totalEarned.formatted())")
                            .font(GameFont.font(.terminal, size: 9))
                    }
                }
                .font(GameFont.font(.terminal, size: 12))
                .foregroundColor(Color(red: 0.35, green: 0.95, blue: 0.35))
                .padding(.trailing, 12)
                .padding(.top, geo.size.height * 0.032)
                .frame(width: geo.size.width, height: geo.size.height, alignment: .topTrailing)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
    }

    /// A tap picks a menu line; a second tap on the lit line takes it, the way
    /// the original's cursor and Enter do.
    private func choose(_ index: Int, action: () -> Void) {
        if selection == index {
            action()
        } else {
            selection = index
        }
    }

    private var version: String {
        let short = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.1"
        return "V\(short)"
    }
}

/// The dark sky behind the title screen, filled with the original's stars.
struct StarField: View {
    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)),
                         with: .color(Color(red: 0.02, green: 0.02, blue: 0.06)))
            for index in 0..<170 {
                let x = CGFloat((index * 7919) % 1000) / 1000 * size.width
                let y = CGFloat((index * 104_729) % 1000) / 1000 * size.height
                let radius: CGFloat = index % 9 == 0 ? 1.5 : 0.8
                let alpha: Double = index % 3 == 0 ? 0.85 : 0.45
                let rect = CGRect(x: x, y: y, width: radius * 2, height: radius * 2)
                context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(alpha)))
            }
        }
        .ignoresSafeArea()
    }
}

/// A menu line inside the original's CRT monitor, lit by a green bar when picked.
struct MenuChoice: View {
    private let title: String
    private let selected: Bool
    private let dimmed: Bool
    private let action: () -> Void

    init(_ title: String, selected: Bool = false, dimmed: Bool = false,
         action: @escaping () -> Void) {
        self.title = title
        self.selected = selected
        self.dimmed = dimmed
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(GameFont.font(.terminal, size: 14))
                .foregroundColor(selected
                    ? Color(red: 0.04, green: 0.22, blue: 0.08)
                    : Color(red: 0.35, green: 0.95, blue: 0.35).opacity(dimmed ? 0.35 : 1))
                .padding(.horizontal, 5)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(selected
                            ? Color(red: 0.35, green: 0.95, blue: 0.35)
                            : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .disabled(dimmed)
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
            RunSummary(depth: model.maxDepth,
                       earned: model.save.totalEarned,
                       cargo: model.cargoValue(),
                       cargoLabel: "Cargo lost")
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
            RunSummary(depth: model.maxDepth,
                       earned: model.save.totalEarned,
                       cargo: model.cargoValue(),
                       cargoLabel: "Cargo kept")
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

/// The run's totals under an end-of-run card's heading: the deepest depth
/// reached, what the runs have earned and what became of the cargo in the
/// bay, as plain lines in the same style as the pause card's depth and money.
private struct RunSummary: View {
    let depth: Double
    let earned: Int
    let cargo: Int
    let cargoLabel: String

    var body: some View {
        VStack(spacing: 3) {
            Text("Deepest: \(Int(depth).formatted()) ft.")
                .foregroundColor(.white)
            Text("Earned: $\(earned.formatted())")
                .foregroundColor(.yellow)
            Text("\(cargoLabel): $\(cargo.formatted())")
                .foregroundColor(.white)
        }
        .font(GameFont.font(.hud, size: 13))
        .multilineTextAlignment(.center)
    }
}

// MARK: - Inventory, help and options

struct InventoryView: View {
    @EnvironmentObject var model: GameViewModel

    private struct CargoLine: Identifiable {
        let ore: OreKind
        let count: Int
        var id: String { ore.rawValue }
    }

    private var cargoLines: [CargoLine] {
        model.save.cargo.compactMap { key, count in
            guard let ore = OreKind(rawValue: key), count > 0 else { return nil }
            return CargoLine(ore: ore, count: count)
        }
        .sorted { $0.ore.value > $1.ore.value }
    }

    var body: some View {
        OverlayCard(springsIn: true) {
            HStack {
                Text("INVENTORY")
                    .font(.system(size: 18, weight: .black, design: .rounded))
                    .foregroundColor(.yellow)
                Spacer()
                Button("CLOSE") {
                    withAnimation(.easeOut(duration: 0.18)) {
                        model.showingInventory = false
                    }
                }
                .buttonStyle(.bordered)
            }
            if let art = PixelArtFactory.bundledImage("hud_inventory") {
                Image(uiImage: art)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 54)
            }
            Text("Cargo bay · \(model.cargoWeight) of \(model.cargoCapacity)")
                .font(.system(size: 12, weight: .heavy, design: .monospaced))
                .foregroundColor(.white)
            if cargoLines.isEmpty {
                Text("The cargo bay is empty.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            ForEach(cargoLines) { line in
                HStack(spacing: 8) {
                    if let icon = PixelArtFactory.bundledImage("cargo_\(line.ore.rawValue)") {
                        Image(uiImage: icon)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 24, height: 24)
                    }
                    Text(line.ore.displayName)
                        .font(.system(size: 13, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Spacer()
                    Text("×\(line.count)")
                        .font(.system(size: 12, weight: .heavy, design: .monospaced))
                        .foregroundColor(.white)
                    Text("$\((line.ore.value * line.count).formatted())")
                        .font(.system(size: 12, weight: .heavy, design: .monospaced))
                        .foregroundColor(.yellow)
                }
            }
            Text("EQUIPMENT")
                .font(.system(size: 12, weight: .heavy, design: .monospaced))
                .foregroundColor(.green)
            ForEach(UpgradeCategory.allCases) { category in
                HStack(spacing: 8) {
                    let tier = model.tier(category)
                    if let picture = PixelArtFactory.bundledImage("upgrade_\(category.rawValue)_\(min(tier, category.maxTier))") {
                        Image(uiImage: picture)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 34, height: 34)
                    }
                    Text(category.name(forTier: tier))
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Spacer()
                    Text(category.formattedValue(tier: tier))
                        .font(.system(size: 11, weight: .heavy, design: .monospaced))
                        .foregroundColor(.white)
                }
            }
            Text("Items")
                .font(.system(size: 12, weight: .heavy, design: .monospaced))
                .foregroundColor(.green)
            ForEach(ConsumableKind.allCases) { item in
                HStack(spacing: 8) {
                    Image(systemName: item.symbolName)
                        .frame(width: 24)
                        .foregroundColor(Color(uiColor: item.tint))
                    Text(item.displayName)
                        .font(.system(size: 12, weight: .bold, design: .rounded))
                        .foregroundColor(.white)
                    Spacer()
                    Text("×\(model.count(item))")
                        .font(.system(size: 12, weight: .heavy, design: .monospaced))
                        .foregroundColor(.white)
                }
            }
        }
    }
}

struct HelpView: View {
    @EnvironmentObject var model: GameViewModel

    private struct Section: Identifiable {
        let title: String
        let text: String
        var id: String { title }
    }

    /// The original's instructions list, worded for the touch stick and the
    /// HUD buttons this game uses instead of the original's keys.
    private static let sections: [Section] = [
        Section(title: "Control your pod",
                text: "Hold up on the stick to fly, and let go and the pod falls. Hold down to drill the ground beneath you, or hold left or right to cut sideways."),
        Section(title: "Trade minerals",
                text: "Fly over the Mineral Processor to sell your cargo, the Fuel Station to refuel, the Junk Shop to repair or buy items, and the Upgrade Shop to fit better parts."),
        Section(title: "Open Inventory",
                text: "Tap INV in the top right corner to see your cargo, your parts and the items you carry. HELP opens this screen; OPTIONS opens the analyzer to save the game and set the music and the sound."),
        Section(title: "Use Nanobots",
                text: "Tap REP and the hull repair nanobots patch up to 30 points of hull, anywhere you are."),
        Section(title: "Use Dynamite",
                text: "Tap DYN to set off a stick of dynamite: it clears a small pocket of rock, and the pod takes a knock if it is close."),
        Section(title: "Use Plastic Explosives",
                text: "Tap C4 to set off the plastic explosives: a much bigger blast that clears a wide area around the pod."),
        Section(title: "Use Quantum Teleporter",
                text: "Tap QTM and the teleporter sends the pod up somewhere above the surface. Where it lands is anyone's guess."),
        Section(title: "Use Matter Transmitter",
                text: "Tap MAT and the transmitter beams the pod straight back to the surface."),
    ]

    var body: some View {
        OverlayCard(springsIn: true) {
            Text("HOW TO MINE")
                .font(.system(size: 18, weight: .black, design: .rounded))
                .foregroundColor(.yellow)
            if let art = PixelArtFactory.bundledImage("hud_help") {
                Image(uiImage: art)
                    .resizable()
                    .scaledToFit()
                    .frame(maxHeight: 54)
            }
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Self.sections) { section in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(section.title.uppercased())
                                .font(GameFont.font(.terminal, size: 12))
                                .foregroundColor(Color(red: 0.36, green: 0.95, blue: 0.40))
                            Text(section.text)
                                .font(.system(size: 13, design: .rounded))
                                .foregroundColor(.white)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 380)
            Button("Back") {
                withAnimation(.easeOut(duration: 0.18)) {
                    model.showingHelp = false
                }
            }
            .buttonStyle(.borderedProminent)
        }
    }
}

/// The options card: the original's Quantum Particle State Analyzer 6000, a
/// dark green screen in a grey frame that asks about saving, with the mute
/// toggle, New Game and Back kept beneath the save section.
struct OptionsView: View {
    @EnvironmentObject var model: GameViewModel
    /// True once YES has written the save: the screen then shows the
    /// original's confirmation until OK closes the card.
    @State private var saved = false
    @State private var shown = false

    private let screenGreen = Color(red: 0.09, green: 0.24, blue: 0.13)
    private let textGreen = Color(red: 0.36, green: 0.95, blue: 0.40)

    var body: some View {
        ZStack {
            Color.black.opacity(0.72)
                .ignoresSafeArea()
            VStack(spacing: 0) {
                Text("QUANTUM PARTICLE STATE ANALYZER 6000")
                    .font(GameFont.font(.terminal, size: 12, weight: .semibold))
                    .foregroundColor(textGreen)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(Color(white: 0.42))

                VStack(spacing: 14) {
                    saveSection
                    Toggle(isOn: $model.isMusicMuted) {
                        Text("MUSIC")
                            .font(GameFont.font(.terminal, size: 13))
                            .foregroundColor(.white)
                    }
                    Slider(value: $model.musicVolume, in: 0...1)
                        .tint(textGreen)
                        .accessibilityLabel("Music volume")
                        .padding(.horizontal, 4)
                    Button("New Game") {
                        withAnimation(.easeOut(duration: 0.18)) {
                            model.showingOptions = false
                        }
                        model.startNewGame()
                    }
                    .buttonStyle(.bordered)
                    Button("Back") {
                        withAnimation(.easeOut(duration: 0.18)) {
                            model.showingOptions = false
                        }
                    }
                    .buttonStyle(.borderedProminent)
                }
                .padding(20)
                .frame(maxWidth: .infinity)
                .background(screenGreen)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color(white: 0.42), lineWidth: 3)
            )
            .frame(maxWidth: 340)
            .padding(28)
            .scaleEffect(shown ? 1 : 0.9)
            .opacity(shown ? 1 : 0)
        }
        .onAppear {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                shown = true
            }
        }
    }

    /// The save section in the middle of the screen: the original asks
    /// whether to save, then confirms once YES has written the file.
    @ViewBuilder
    private var saveSection: some View {
        if saved {
            VStack(spacing: 12) {
                Text("Game Saved Successfully!")
                    .font(GameFont.font(.terminal, size: 17))
                    .foregroundColor(textGreen)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                greenButton("OK") {
                    withAnimation(.easeOut(duration: 0.18)) {
                        model.showingOptions = false
                    }
                }
            }
            .frame(maxWidth: .infinity)
        } else {
            VStack(spacing: 8) {
                Text("Would you like to Save your game?")
                    .font(GameFont.font(.terminal, size: 14))
                    .foregroundColor(textGreen)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                Text("(Saving will reset your current score)")
                    .font(GameFont.font(.terminal, size: 12, weight: .regular))
                    .foregroundColor(textGreen)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 16) {
                    greenButton("YES") {
                        model.saveProgress()
                        saved = true
                    }
                    greenButton("NO") {
                        withAnimation(.easeOut(duration: 0.18)) {
                            model.showingOptions = false
                        }
                    }
                }
                .padding(.top, 4)
            }
            .frame(maxWidth: .infinity)
        }
    }

    /// One of the save screen's green buttons, in flat colour.
    private func greenButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(GameFont.font(.terminal, size: 15))
                .foregroundColor(textGreen)
                .frame(width: 72, height: 34)
                .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color(white: 0.06).opacity(0.55)))
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .stroke(textGreen.opacity(0.85), lineWidth: 1.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The pause card over the darkened mine when the player comes back to a run
/// they left: the same plain dark card as the options, the current depth and
/// money, and RESUME or BACK TO TITLE.
struct PauseView: View {
    @EnvironmentObject var model: GameViewModel

    var body: some View {
        OverlayCard(springsIn: true) {
            Text("PAUSED")
                .font(GameFont.font(.heading, size: 18))
                .foregroundColor(.yellow)
            Text("\(Int(model.depth)) ft.")
                .font(GameFont.font(.hud, size: 15))
                .foregroundColor(.white)
            Text("$" + model.money.formatted())
                .font(GameFont.font(.hud, size: 15))
                .foregroundColor(.yellow)
            HStack(spacing: 12) {
                Button("RESUME") {
                    withAnimation(.easeOut(duration: 0.18)) {
                        model.resumeRun()
                    }
                }
                .buttonStyle(.borderedProminent)
                Button("BACK TO TITLE") {
                    withAnimation(.easeOut(duration: 0.18)) {
                        model.leaveRun()
                    }
                }
                .buttonStyle(.bordered)
            }
        }
    }
}
