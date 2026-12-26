//
//  GameViewModel.swift
//  Motherload
//
//  Single source of truth shared by SwiftUI and the SpriteKit scene.
//

import Foundation
import CoreGraphics
import Combine

// MARK: - Touch input

/// Plain box the SwiftUI controls write into and the scene drains every frame.
/// Everything happens on the main thread, so no locking is needed.
final class InputState {
    enum Action {
        case dynamite
        case plasticExplosive
        case reserveFuel
        case hullRepair
        case teleporter
        case quantumTeleporter
        case respawn
        case newGame
        /// Mr. Natas's wired bonus, popped up at the pod in the mine.
        case bonus(Int)
    }

    /// x: -1 left … 1 right, y: -1 down … 1 up
    var direction: CGVector = .zero
    private var queued: [Action] = []

    func push(_ action: Action) {
        queued.append(action)
    }

    func drain() -> [Action] {
        guard !queued.isEmpty else { return [] }
        let actions = queued
        queued.removeAll(keepingCapacity: true)
        return actions
    }

    func reset() {
        direction = .zero
        queued.removeAll()
    }
}

// MARK: - View model

final class GameViewModel: ObservableObject {

    // Persisted
    @Published private(set) var save: SaveData

    // Live telemetry written by the scene
    @Published var fuel: Double = 0
    @Published var hull: Double = 0
    @Published var depth: Double = 0
    @Published var isAtSurface: Bool = true
    @Published var statusMessage: String? = nil
    /// Bumped each time Mr. Natas's bonus lands in the account, so the HUD's
    /// money reading can flash green as the wired money arrives.
    @Published var bonusPulse: Int = 0
    /// Bumped each time the pod's depth passes a whole thousand feet, so the
    /// HUD's depth readout can tick white as the run goes deeper or back up.
    @Published var depthPulse: Int = 0
    /// Bumped each time the hull repair nanobots patch the hull while the pod
    /// is down in the mine, so the HUD's hull tank can flash green as the
    /// hull mends.
    @Published var hullHealPulse: Int = 0
    /// The last whole thousand feet the pod's depth passed.
    private var depthTier: Int = 0
    @Published var bossHealth: Double = Boss.firstFormHealth
    @Published var bossActive: Bool = false
    @Published var hasStarted: Bool = false
    /// True while the New Game intro plays: the iris, the mother ship and the
    /// pod's drop, before the HUD and the first transmission come in.
    @Published var showingIntro: Bool = false
    @Published var nearBuilding: BuildingKind? = nil

    /// The first transmission waits until this time after the intro, as the
    /// original pauses a moment before Mr. Natas calls in.
    private var transmissionsAllowedAt: TimeInterval = 0
    /// The deepest depth this run has reached and the earnings it began
    /// with, so the title's log of the last runs can tally it when it ends.
    private var runDepth: Double = 0
    private var runStartEarned: Int = 0
    /// The best depth recorded before this run, and whether the run has
    /// already passed it and popped its NEW DEPTH line.
    private var recordDepth: Double = 0
    private var recordBroken = false
    /// The value of the cargo that was in the bay when a breach ended the run,
    /// kept for the HULL BREACHED card after the bay itself has been emptied.
    @Published private(set) var lostCargoValue: Int = 0

    /// Modal presentation
    @Published var activeBuilding: BuildingKind? = nil
    @Published var activeTransmission: Transmission? = nil
    /// True while the open transmission came in deep enough near the core for
    /// the radio to break up, so the overlay garbles it.
    @Published var transmissionInterference: Bool = false
    @Published var showingVictory: Bool = false
    @Published var showingGameOver: Bool = false
    @Published var showingMenu: Bool = true
    @Published var podBreaking: Bool = false
    @Published var showingInventory: Bool = false
    @Published var showingHelp: Bool = false
    @Published var showingOptions: Bool = false
    /// The player left a run and came back: the pause card covers the scene
    /// until they pick RESUME or go back to the title.
    @Published var showingPause: Bool = false

    // Audio
    @Published var isMusicMuted: Bool {
        didSet {
            save.musicMuted = isMusicMuted
            AudioEngine.shared.isMusicMuted = isMusicMuted
            SaveStore.save(save)
        }
    }
    @Published var isSoundMuted: Bool {
        didSet {
            save.soundMuted = isSoundMuted
            AudioEngine.shared.isSoundMuted = isSoundMuted
            SaveStore.save(save)
        }
    }
    @Published var musicVolume: Double {
        didSet {
            save.musicVolume = musicVolume
            AudioEngine.shared.musicVolume = musicVolume
            SaveStore.save(save)
        }
    }
    @Published var soundVolume: Double {
        didSet {
            save.soundVolume = soundVolume
            AudioEngine.shared.soundVolume = soundVolume
            SaveStore.save(save)
        }
    }

    let input = InputState()
    private var statusToken = 0

    init() {
        let loaded = SaveStore.load() ?? SaveData()
        save = loaded
        isMusicMuted = loaded.musicMuted
        isSoundMuted = loaded.soundMuted
        musicVolume = loaded.musicVolume
        soundVolume = loaded.soundVolume
        AudioEngine.shared.isMusicMuted = loaded.musicMuted
        AudioEngine.shared.isSoundMuted = loaded.soundMuted
        AudioEngine.shared.musicVolume = loaded.musicVolume
        AudioEngine.shared.soundVolume = loaded.soundVolume
        AudioEngine.shared.setDrillTier(tier(.drill))
        // Fuel and hull are restored by the scene on its first frame.
    }

    // MARK: Cargo & derived stats

    var cargoWeight: Int {
        save.cargo.reduce(0) { partial, entry in
            guard let ore = OreKind(rawValue: entry.key) else { return partial }
            return partial + ore.weight * entry.value
        }
    }

    var cargoUnitCount: Int {
        save.cargo.values.reduce(0, +)
    }

    var cargoCapacity: Int { Int(UpgradeCategory.cargoBay.value(forTier: tier(.cargoBay))) }
    var maxFuel: Double { UpgradeCategory.fuelTank.value(forTier: tier(.fuelTank)) }
    var maxHull: Double { UpgradeCategory.hull.value(forTier: tier(.hull)) }
    var drillPower: Double { UpgradeCategory.drill.value(forTier: tier(.drill)) }
    /// The engine tier is a speed in tiles per second, as in the original.
    var topSpeed: CGFloat { CGFloat(UpgradeCategory.engine.value(forTier: tier(.engine))) * World.tile }
    var heatTolerance: Double { UpgradeCategory.radiator.value(forTier: tier(.radiator)) }
    var money: Int { save.money }
    var maxDepth: Double { save.maxDepth }

    func tier(_ category: UpgradeCategory) -> Int {
        save.tiers[category.rawValue] ?? 0
    }

    func count(_ kind: ConsumableKind) -> Int {
        save.consumables[kind.rawValue] ?? 0
    }

    var cargoCapacityFraction: Double {
        let cap = max(1, cargoCapacity)
        return min(1.0, Double(cargoWeight) / Double(cap))
    }

    var fuelFraction: Double { max(0, min(1, fuel / max(1, maxFuel))) }
    var hullFraction: Double { max(0, min(1, hull / max(1, maxHull))) }

    /// The fuel needed to climb straight back to the surface from a depth in
    /// feet, burning thrust and idle fuel at the engine currently fitted,
    /// plus a margin that grows with the climb and leaves room to turn round
    /// and finish the tile being cut.
    func fuelToClimb(toSurfaceFrom depth: Double) -> Double {
        let depthTiles = max(0, depth) / Double(World.feetPerTile)
        let engine = UpgradeCategory.engine.value(forTier: tier(.engine))
        guard engine > 0 else { return 0 }
        let climbSeconds = depthTiles / engine
        let climbFuel = (Tuning.thrustFuelPerSecond + Tuning.idleFuelPerSecond) * climbSeconds
        return climbFuel + 0.75 + 0.25 * climbFuel
    }

    /// True when the fuel left no longer covers the climb home plus its
    /// margin: blinks the fuel tank and sounds the low-fuel beep.
    func lowOnFuel(depth: Double, atSurface: Bool) -> Bool {
        guard !atSurface else { return false }
        return fuel <= fuelToClimb(toSurfaceFrom: depth)
    }

    var isLowOnFuel: Bool { lowOnFuel(depth: depth, atSurface: isAtSurface) }

    var isModalPresented: Bool {
        activeBuilding != nil || activeTransmission != nil || showingVictory || showingGameOver
            || showingInventory || showingHelp || showingOptions || showingPause
    }

    // MARK: Session flow

    func beginGame() {
        showingMenu = false
        hasStarted = true
        if fuel <= 0 { fuel = maxFuel }
        if hull <= 0 { hull = maxHull }
        save.runs = max(1, save.runs)
        runDepth = 0
        runStartEarned = save.totalEarned
        recordDepth = save.maxDepth
        recordBroken = false
        lostCargoValue = 0
        SaveStore.save(save)
    }

    func startNewGame() {
        SaveStore.clear()
        save = SaveData()
        save.musicMuted = isMusicMuted
        save.soundMuted = isSoundMuted
        save.musicVolume = musicVolume
        save.soundVolume = soundVolume
        AudioEngine.shared.isMusicMuted = isMusicMuted
        AudioEngine.shared.isSoundMuted = isSoundMuted
        AudioEngine.shared.musicVolume = musicVolume
        AudioEngine.shared.soundVolume = soundVolume
        AudioEngine.shared.setDrillTier(0)
        fuel = maxFuel
        hull = maxHull
        depth = 0
        depthTier = 0
        // A New Game starts a fresh log of the last runs.
        save.recentRuns = []
        runDepth = 0
        runStartEarned = 0
        recordDepth = 0
        recordBroken = false
        lostCargoValue = 0
        bossHealth = Boss.firstFormHealth
        bossActive = false
        activeBuilding = nil
        activeTransmission = nil
        transmissionInterference = false
        showingVictory = false
        showingGameOver = false
        showingMenu = false
        hasStarted = true
        showingPause = false
        showingIntro = true
        transmissionsAllowedAt = 0
        input.reset()
        input.push(.newGame)
        SaveStore.save(save)
    }

    /// The player comes back to a run they left: the scene waits on the pause
    /// card until they pick RESUME or go back to the title.
    func pauseRun() {
        guard hasStarted, !showingMenu, !showingIntro, !isModalPresented, !podBreaking else {
            return
        }
        showingPause = true
        input.reset()
    }

    /// RESUME puts the player back in the mine where they left off.
    func resumeRun() {
        showingPause = false
    }

    /// BACK TO TITLE leaves the run and returns to the title menu.
    func leaveRun() {
        showingPause = false
        saveProgress()
        input.reset()
        showingMenu = true
    }

    /// The intro's mother ship has left the pod at the surface: the HUD comes
    /// in and, a moment later as in the original, so does Mr. Natas.
    func finishIntro() {
        guard showingIntro else { return }
        showingIntro = false
        transmissionsAllowedAt = Date().timeIntervalSinceReferenceDate + 1.1
    }

    func saveProgress() {
        refreshWorld()
        SaveStore.save(save)
    }

    /// The floating save device at the surface saves the run when the pod
    /// comes alongside it.
    func saveAtDevice() {
        refreshWorld()
        SaveStore.save(save)
        AudioEngine.shared.play(.purchase)
        flash("Save device: progress saved")
    }

    /// The scene's live mine state while a run is in progress, so a save taken
    /// mid-dive from the options card or as the app backgrounds keeps every
    /// tunnel cleared so far instead of the last surface snapshot.
    var liveWorld: (() -> (seed: UInt64, mined: [Int])?)?

    /// Copies the live mine into the save before it is written to disk, leaving
    /// it alone when no scene is attached.
    private func refreshWorld() {
        guard let state = liveWorld?() else { return }
        if save.worldSeed != state.seed || save.minedTiles != state.mined {
            save.worldSeed = state.seed
            save.minedTiles = state.mined
        }
    }

    // MARK: Telemetry from the scene

    func reportDepth(_ depth: Double, atSurface: Bool) {
        if abs(self.depth - depth) > 0.5 { self.depth = depth }
        if self.isAtSurface != atSurface { self.isAtSurface = atSurface }
    }

    func setBossHealth(_ value: Double) {
        bossHealth = max(0, min(Boss.trueFormHealth, value))
        bossActive = true
    }

    func clearBoss() {
        bossActive = false
        bossHealth = Boss.firstFormHealth
    }

    // MARK: Haptics

    /// Plays one of the run's taps unless the sound is muted or a shop or any
    /// other overlay is covering the mine.
    func runTap(_ kind: RunHaptic) {
        guard hasStarted, !isSoundMuted, !showingMenu, !showingIntro, !isModalPresented else { return }
        Haptics.tap(kind)
    }

    // MARK: Status lines

    func flash(_ message: String) {
        statusToken += 1
        let token = statusToken
        statusMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self] in
            guard let self, self.statusToken == token else { return }
            self.statusMessage = nil
        }
    }

    // MARK: Cargo / fuel / hull mutations

    @discardableResult
    func collect(_ ore: OreKind) -> Bool {
        // The original treasures pay out at once and take no room in the cargo bay.
        if ore.isArtifact {
            save.money += ore.value
            save.totalEarned += ore.value
            objectWillChange.send()
            return true
        }
        guard cargoWeight + ore.weight <= cargoCapacity else {
            flash("Cargo bay full — \(ore.displayName) left behind")
            return false
        }
        save.cargo[ore.rawValue, default: 0] += 1
        // keep the published object in sync for the HUD
        objectWillChange.send()
        return true
    }

    func consumeFuel(_ amount: Double) {
        guard amount > 0 else { return }
        fuel = max(0, fuel - amount)
    }

    func refillFuel(fraction: Double = 1.0) {
        fuel = min(maxFuel, fuel + maxFuel * fraction)
    }

    @discardableResult
    func damageHull(_ amount: Double) -> Bool {
        guard amount > 0 else { return false }
        hull = max(0, hull - amount)
        if hull <= 0 {
            runTap(.breach)
            endRun()
            return true
        }
        return false
    }

    /// The original kills the miner when the tank runs dry.
    func outOfFuel() {
        guard fuel <= 0, !showingGameOver else { return }
        flash("Out of fuel")
        endRun()
    }

    func endRun() {
        guard !showingGameOver, !podBreaking else { return }
        input.reset()
        AudioEngine.shared.play(.explosion, volume: 1.0)
        // A hull breach ends the run at once: the cargo bay is emptied and
        // the run is written to the log before the save goes to disk, so
        // quitting on the breach card can never bring the lost cargo back.
        lostCargoValue = cargoValue()
        save.cargo.removeAll()
        recordRun()
        objectWillChange.send()
        // Let the pod break up on screen before the breach card covers it.
        podBreaking = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
            self?.podBreaking = false
            self?.showingGameOver = true
        }
    }

    // MARK: Transmissions

    func checkTransmission(depth: Double) {
        guard activeTransmission == nil, activeBuilding == nil, !showingIntro,
              Date().timeIntervalSinceReferenceDate >= transmissionsAllowedAt else { return }
        for transmission in Transmissions.all where depth >= transmission.depth {
            if !save.seenTransmissions.contains(transmission.id) {
                activeTransmission = transmission
                // Down near the core the radio breaks up: the call opens on a
                // burst of static and only then gives its usual ping, while
                // the mine's own callers ring as they always do.
                let garbled = depth >= Transmissions.interferenceDepth
                transmissionInterference = garbled
                if garbled {
                    AudioEngine.shared.play(.radioStatic, volume: 0.55)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.42) { [weak self] in
                        guard let self, self.activeTransmission?.id == transmission.id else { return }
                        AudioEngine.shared.play(.radioPing, volume: 0.6)
                    }
                } else {
                    // The radio call opens: its soft ping rings as it comes in,
                    // before the letters type out.
                    AudioEngine.shared.play(.radioPing, volume: 0.6)
                }
                AudioEngine.shared.play(.transmission)
                return
            }
        }
    }

    func dismissTransmission() {
        guard let transmission = activeTransmission else { return }
        activeTransmission = nil
        transmissionInterference = false
        // The call is only marked as seen as it closes, saved together with
        // whatever bonus it carries, so closing the app while the radio panel
        // is open cannot swallow the payout: the call reopens and pays once.
        if !save.seenTransmissions.contains(transmission.id) {
            save.seenTransmissions.append(transmission.id)
        }
        let bonus = transmission.bonus
        if bonus > 0 {
            // The original's intercom wires the bonus in as it closes: the money
            // lands in the account and the top-left earnings rise with it.
            save.money += bonus
            save.totalEarned += bonus
            bonusPulse &+= 1
            objectWillChange.send()
            AudioEngine.shared.play(.purchase)
            // The popup rises at the pod in the mine as the original's does.
            input.push(.bonus(bonus))
        }
        SaveStore.save(save)
    }

    // MARK: Consumables

    @discardableResult
    func useConsumable(_ kind: ConsumableKind) -> Bool {
        let owned = count(kind)
        guard owned > 0 else {
            flash("No \(kind.displayName) left — the Junk Shop sells them")
            return false
        }
        save.consumables[kind.rawValue] = owned - 1
        objectWillChange.send()
        return true
    }

    @discardableResult
    func buy(_ kind: ConsumableKind) -> Bool {
        guard save.money >= kind.price else {
            flash("Not enough cash for \(kind.displayName)")
            return false
        }
        save.money -= kind.price
        save.consumables[kind.rawValue, default: 0] += 1
        AudioEngine.shared.play(.purchase)
        SaveStore.save(save)
        return true
    }

    // MARK: Surface services

    /// Fuel is sold at one dollar a litre and the full price is charged:
    /// a part-litre rounds up to the whole dollar, the same on every button,
    /// so no purchase can sell the fraction for free.
    private func fuelPrice(for litres: Double) -> Int {
        max(1, Int(litres.rounded(.up)))
    }

    /// The litres written on the status line: whole litres as they are and a
    /// part-litre to one decimal place, matching the amount pumped and paid for.
    private func litreText(_ litres: Double) -> String {
        let rounded = (litres * 10).rounded() / 10
        if abs(rounded - rounded.rounded()) < 0.001 {
            return String(Int(rounded.rounded()))
        }
        return String(format: "%.1f", rounded)
    }

    @discardableResult
    func buyFuel(fraction: Double = 1.0) -> Bool {
        let missing = maxFuel - fuel
        guard missing > 0.5 else {
            flash("Tank is already full")
            return false
        }
        let litres = min(missing, maxFuel * fraction)
        let price = fuelPrice(for: litres)
        guard save.money >= price else {
            flash("Not enough cash to refuel")
            return false
        }
        save.money -= price
        fuel += litres
        AudioEngine.shared.play(.refuel)
        SaveStore.save(save)
        flash("Refuelled \(litreText(litres)) L for $\(price)")
        return true
    }

    /// Buys up to that many dollars' worth of fuel, one dollar a litre.
    @discardableResult
    func buyFuel(dollars: Int) -> Bool {
        let missing = maxFuel - fuel
        guard missing > 0.5 else {
            flash("Tank is already full")
            return false
        }
        let litres = min(missing, Double(dollars))
        let price = fuelPrice(for: litres)
        guard save.money >= price else {
            flash("Not enough cash to refuel")
            return false
        }
        save.money -= price
        fuel += litres
        AudioEngine.shared.play(.refuel)
        SaveStore.save(save)
        flash("Refuelled \(litreText(litres)) L for $\(price)")
        return true
    }

    /// Fills the tank, paying for what it takes.
    @discardableResult
    func fillFuelTank() -> Bool {
        let missing = maxFuel - fuel
        guard missing > 0.5 else {
            flash("Tank is already full")
            return false
        }
        let price = fuelPrice(for: missing)
        guard save.money >= price else {
            flash("Not enough cash to refuel")
            return false
        }
        save.money -= price
        fuel = maxFuel
        AudioEngine.shared.play(.refuel)
        SaveStore.save(save)
        flash("Refuelled \(litreText(missing)) L for $\(price)")
        return true
    }

    @discardableResult
    func repairHull() -> Bool {
        let missing = maxHull - hull
        guard missing > 0.5 else {
            flash("Hull is already pristine")
            return false
        }
        // The original junk shop charges 15 dollars for each point of hull.
        let price = max(15, Int((missing * 15.0).rounded(.up)))
        guard save.money >= price else {
            flash("Not enough cash for repairs")
            return false
        }
        save.money -= price
        hull = maxHull
        AudioEngine.shared.play(.repair)
        SaveStore.save(save)
        flash("Hull repaired for $\(price)")
        return true
    }

    /// Repairs up to that many dollars' worth of hull, 15 dollars a point.
    @discardableResult
    func repairHull(dollars: Int) -> Bool {
        let missing = maxHull - hull
        guard missing > 0.5 else {
            flash("Hull is already pristine")
            return false
        }
        let points = min(missing, Double(dollars) / 15)
        let price = max(15, Int((points * 15).rounded(.up)))
        guard save.money >= price else {
            flash("Not enough cash for repairs")
            return false
        }
        save.money -= price
        hull = min(maxHull, hull + points)
        AudioEngine.shared.play(.repair)
        SaveStore.save(save)
        flash("Hull repaired for $\(price)")
        return true
    }

    /// Repairs the whole hull, paying for what it takes.
    @discardableResult
    func totalRepair() -> Bool {
        repairHull()
    }

    func cargoValue() -> Int {
        save.cargo.reduce(0) { partial, entry in
            guard let ore = OreKind(rawValue: entry.key) else { return partial }
            return partial + ore.value * entry.value
        }
    }

    @discardableResult
    func sellCargo() -> Int {
        let total = cargoValue()
        guard total > 0 else {
            flash("The processor has nothing to buy")
            return 0
        }
        save.money += total
        save.totalEarned += total
        save.cargo.removeAll()
        objectWillChange.send()
        AudioEngine.shared.play(.sale)
        SaveStore.save(save)
        flash("Cargo sold for $\(total)")
        return total
    }

    @discardableResult
    func buyUpgrade(_ category: UpgradeCategory) -> Bool {
        buyUpgrade(category, to: tier(category) + 1)
    }

    /// Buys a pod component tier; as in the original shop, it has to be a
    /// better part than the one already fitted.
    @discardableResult
    func buyUpgrade(_ category: UpgradeCategory, to newTier: Int) -> Bool {
        let current = tier(category)
        guard newTier > current else {
            flash("\(category.name(forTier: newTier)) is not better than \(category.name(forTier: current))")
            return false
        }
        let target = min(newTier, category.maxTier)
        let price = category.price(forTier: target)
        guard save.money >= price else {
            flash("You need $\(price.formatted()) to buy \(category.name(forTier: target))")
            return false
        }
        save.money -= price
        save.tiers[category.rawValue] = target
        if category == .drill { AudioEngine.shared.setDrillTier(target) }
        AudioEngine.shared.play(.upgrade)
        if category == .fuelTank { fuel = maxFuel }
        if category == .hull { hull = maxHull }
        SaveStore.save(save)
        flash("\(category.displayName): \(category.name(forTier: target))")
        return true
    }

    // MARK: Scene coordination

    var hasSavedGame: Bool { save.worldSeed != 0 }

    func setNearBuilding(_ kind: BuildingKind?) {
        if nearBuilding != kind { nearBuilding = kind }
    }

    /// Records the depth readouts, and says true the moment the run passes
    /// the best depth recorded before it, so the scene can pop NEW DEPTH.
    @discardableResult
    func updateDepth(_ depth: Double, atSurface: Bool) -> Bool {
        if abs(self.depth - depth) > 0.5 { self.depth = depth }
        if isAtSurface != atSurface { isAtSurface = atSurface }
        if depth > save.maxDepth { save.maxDepth = depth }
        if depth > runDepth { runDepth = depth }
        // Each whole thousand feet the pod passes on the way down or back up
        // ticks the depth readout; at the surface it settles back to zero.
        if atSurface {
            depthTier = 0
        } else {
            let tier = Int(depth / 1_000)
            if tier != depthTier {
                depthTier = tier
                depthPulse &+= 1
            }
        }
        guard !atSurface, !recordBroken, depth > recordDepth else { return false }
        recordBroken = true
        return true
    }

    func storeWorld(seed: UInt64, mined: [Int]) {
        save.worldSeed = seed
        save.minedTiles = mined
        SaveStore.save(save)
    }

    func addFuel(_ amount: Double) {
        fuel = min(maxFuel, fuel + amount)
    }

    func heal(_ amount: Double) {
        let mended = min(maxHull, hull + amount)
        guard mended > hull else { return }
        hull = mended
        // Only the nanobots heal down in the mine; the HUD's hull tank
        // flashes green as they patch the pod, and stays plain at the surface.
        if !isAtSurface {
            hullHealPulse &+= 1
        }
    }

    /// Back to the surface after a breach (cargo lost) or a victory (cargo kept).
    func respawn(loseCargo: Bool) {
        if loseCargo {
            // The breach already emptied the cargo bay and logged the run as
            // it happened; clearing again only keeps the return idempotent.
            save.cargo.removeAll()
        }
        lostCargoValue = 0
        runDepth = 0
        runStartEarned = save.totalEarned
        depthTier = 0
        recordDepth = save.maxDepth
        recordBroken = false
        fuel = maxFuel
        hull = maxHull
        showingGameOver = false
        showingVictory = false
        podBreaking = false
        activeBuilding = nil
        activeTransmission = nil
        transmissionInterference = false
        input.reset()
        input.push(.respawn)
        SaveStore.save(save)
    }

    // MARK: Victory

    func defeatBoss(bounty: Int) {
        guard !showingVictory else { return }
        save.money += bounty
        save.totalEarned += bounty
        save.defeatedBoss = true
        // The victory card ends the run; the log keeps its deepest depth
        // and what it earned.
        recordRun()
        runDepth = 0
        runStartEarned = save.totalEarned
        recordDepth = save.maxDepth
        recordBroken = false
        input.reset()
        SaveStore.save(save)
        AudioEngine.shared.play(.victory)
        showingVictory = true
    }

    /// Writes the run just ended into the title screen's log of the last
    /// runs, newest first, keeping only the last three.
    private func recordRun() {
        let earned = max(0, save.totalEarned - runStartEarned)
        save.recentRuns.insert(RunRecord(depth: runDepth, earned: earned), at: 0)
        if save.recentRuns.count > 3 {
            save.recentRuns.removeLast(save.recentRuns.count - 3)
        }
        SaveStore.save(save)
        objectWillChange.send()
    }
}
