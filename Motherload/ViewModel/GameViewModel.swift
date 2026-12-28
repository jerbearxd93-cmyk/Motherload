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
        /// Restores a loaded save file's mine into the scene.
        case loadWorld(seed: UInt64, mined: [Int])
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

/// Which choice the title screen's save-file card is making.
enum SlotPickerMode: String, Identifiable, Equatable {
    case load
    case newGame
    var id: String { rawValue }
}

/// One save file's line in the title's slot picker.
struct SaveSlotSummary: Identifiable {
    let id: Int
    let hasSave: Bool
    let maxDepth: Double
    let totalEarned: Int
}

final class GameViewModel: ObservableObject {

    // Persisted: every change to the save goes through `transact`, which
    // publishes once through `objectWillChange`.
    private(set) var save: SaveData

    // Live telemetry written by the scene
    var fuel: Double = 0
    var hull: Double = 0
    var depth: Double = 0
    var isAtSurface: Bool = true
    var statusMessage: String? = nil
    /// Bumped each time Mr. Natas's bonus lands in the account, so the HUD's
    /// money reading can flash green as the wired money arrives.
    var bonusPulse: Int = 0
    /// Bumped each time the pod's depth passes a whole thousand feet, so the
    /// HUD's depth readout can tick white as the run goes deeper or back up.
    var depthPulse: Int = 0
    /// Bumped each time the hull repair nanobots patch the hull while the pod
    /// is down in the mine, so the HUD's hull tank can flash green as the
    /// hull mends.
    var hullHealPulse: Int = 0
    /// The last whole thousand feet the pod's depth passed.
    private var depthTier: Int = 0
    var bossHealth: Double = Boss.firstFormHealth
    var bossActive: Bool = false
    var hasStarted: Bool = false
    /// True while the New Game intro plays: the iris, the mother ship and the
    /// pod's drop, before the HUD and the first transmission come in.
    var showingIntro: Bool = false
    var nearBuilding: BuildingKind? = nil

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
    private(set) var lostCargoValue: Int = 0

    /// Modal presentation
    @Published var activeBuilding: BuildingKind? = nil
    var activeTransmission: Transmission? = nil
    /// True while the open transmission came in deep enough near the core for
    /// the radio to break up, so the overlay garbles it.
    var transmissionInterference: Bool = false
    var showingVictory: Bool = false
    var showingGameOver: Bool = false
    var showingMenu: Bool = true
    var podBreaking: Bool = false
    @Published var showingInventory: Bool = false
    @Published var showingHelp: Bool = false
    @Published var showingOptions: Bool = false
    /// The leaderboard card opened from the title screen's LEADERBOARDS button.
    /// Like the other screen flags it is a plain value, notified through the
    /// model, so a transaction that closes it still publishes just once.
    var showingLeaderboard: Bool = false
    /// The save-file card on the title screen: loading an existing file or
    /// choosing which file a new game starts in.
    var slotPickerMode: SlotPickerMode? = nil
    /// The player left a run and came back: the pause card covers the scene
    /// until they pick RESUME or go back to the title.
    var showingPause: Bool = false

    // Audio
    @Published var isMusicMuted: Bool {
        didSet {
            AudioEngine.shared.isMusicMuted = isMusicMuted
            if save.musicMuted != isMusicMuted {
                transact(foldWorld: false, announce: false) { draft in
                    draft.musicMuted = isMusicMuted
                }
            }
        }
    }
    @Published var isSoundMuted: Bool {
        didSet {
            AudioEngine.shared.isSoundMuted = isSoundMuted
            if save.soundMuted != isSoundMuted {
                transact(foldWorld: false, announce: false) { draft in
                    draft.soundMuted = isSoundMuted
                }
            }
        }
    }
    @Published var musicVolume: Double {
        didSet {
            AudioEngine.shared.musicVolume = musicVolume
            if save.musicVolume != musicVolume {
                transact(foldWorld: false, announce: false) { draft in
                    draft.musicVolume = musicVolume
                }
            }
        }
    }
    @Published var soundVolume: Double {
        didSet {
            AudioEngine.shared.soundVolume = soundVolume
            if save.soundVolume != soundVolume {
                transact(foldWorld: false, announce: false) { draft in
                    draft.soundVolume = soundVolume
                }
            }
        }
    }

    let input = InputState()
    private var statusToken = 0
    /// Set while another save file is being loaded and the scene has not yet
    /// switched its mine over, so the outgoing mine is not folded into it.
    private var awaitingWorldLoad = false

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

    /// The one definition of whether the run is live: the menu, the opening
    /// intro, a shop, the radio call, the inventory, help, options, the pause
    /// card and both end-of-run cards all stop the world until they close.
    /// Attacks, hazards, payouts, chimes and timers ask this before running.
    var isRunLive: Bool {
        hasStarted && !showingMenu && !showingIntro && !isModalPresented && !podBreaking
    }

    // MARK: Transactional state path

    /// Runs one transactional update of the state. Every money, cargo, upgrade,
    /// consumable and world change goes through here: the live mine snapshot
    /// is folded into a draft save first, `change` edits that draft, `live`
    /// applies the matching live state, the finished save is written to disk
    /// once and observers are notified once. High-frequency in-memory updates
    /// such as an ore pickup or the run's record depth skip only the disk
    /// write (`persist: false`); the next save point writes them.
    @discardableResult
    private func transact<Result>(
        persist: Bool = true,
        foldWorld: Bool? = nil,
        status: String? = nil,
        announce: Bool = true,
        live: ((SaveData) -> Void)? = nil,
        _ change: (inout SaveData) -> Result
    ) -> Result {
        var draft = save
        if foldWorld ?? persist {
            foldLiveWorld(into: &draft)
        }
        let result = change(&draft)
        save = draft
        if let status { setStatus(status) }
        live?(draft)
        if persist { persistSave(draft) }
        if announce { objectWillChange.send() }
        return result
    }

    /// Copies the scene's live mine into the save draft, so every save carries
    /// the exact tunnels cleared so far and a breach cannot be written over an
    /// older snapshot.
    private func foldLiveWorld(into draft: inout SaveData) {
        guard !awaitingWorldLoad, let state = liveWorld?() else { return }
        if draft.worldSeed != state.seed || draft.minedTiles != state.mined {
            draft.worldSeed = state.seed
            draft.minedTiles = state.mined
        }
    }

    /// The scene has restored the mine of the save file just loaded, so live
    /// world snapshots can be folded into that file again.
    func worldDidLoad() {
        awaitingWorldLoad = false
    }

    /// The save file currently in use (1 to `SaveStore.slotCount`).
    var activeSlot: Int { SaveStore.currentSlot }

    /// Every save file's summary for the title's slot picker.
    func slotSummaries() -> [SaveSlotSummary] {
        (1...SaveStore.slotCount).map { slot in
            if let data = SaveStore.load(slot: slot), data.worldSeed != 0 {
                return SaveSlotSummary(id: slot, hasSave: true,
                                       maxDepth: data.maxDepth,
                                       totalEarned: data.totalEarned)
            }
            return SaveSlotSummary(id: slot, hasSave: false,
                                   maxDepth: 0, totalEarned: 0)
        }
    }

    /// True when any save file holds a run, so LOAD GAME can open the picker.
    var hasAnySavedGame: Bool {
        (1...SaveStore.slotCount).contains { slot in
            guard let data = SaveStore.load(slot: slot) else { return false }
            return data.worldSeed != 0
        }
    }

    /// The one place the save is written to disk.
    private func persistSave(_ draft: SaveData) {
        SaveStore.save(draft)
    }

    // MARK: Session flow

    func beginGame() {
        transact(live: { _ in
            self.showingMenu = false
            self.showingLeaderboard = false
            self.slotPickerMode = nil
            self.hasStarted = true
            if self.fuel <= 0 { self.fuel = self.maxFuel }
            if self.hull <= 0 { self.hull = self.maxHull }
            self.runDepth = 0
            self.runStartEarned = self.save.totalEarned
            self.recordDepth = self.save.maxDepth
            self.recordBroken = false
            self.lostCargoValue = 0
        }) { draft in
            draft.runs = max(1, draft.runs)
        }
    }

    /// Starts a brand-new game in the save file currently in use. The title's
    /// slot picker and the options card confirm first when that file already
    /// holds a run, so another save is never erased by accident.
    func startNewGame() {
        SaveStore.clear()
        var fresh = SaveData()
        fresh.musicMuted = isMusicMuted
        fresh.soundMuted = isSoundMuted
        fresh.musicVolume = musicVolume
        fresh.soundVolume = soundVolume
        fresh.recentRuns = []
        AudioEngine.shared.isMusicMuted = isMusicMuted
        AudioEngine.shared.isSoundMuted = isSoundMuted
        AudioEngine.shared.musicVolume = musicVolume
        AudioEngine.shared.soundVolume = soundVolume
        AudioEngine.shared.setDrillTier(0)
        if activeBuilding != nil { activeBuilding = nil }
        awaitingWorldLoad = false
        transact(persist: true, foldWorld: false, live: { _ in
            self.fuel = self.maxFuel
            self.hull = self.maxHull
            self.depth = 0
            self.depthTier = 0
            self.runDepth = 0
            self.runStartEarned = 0
            self.recordDepth = 0
            self.recordBroken = false
            self.lostCargoValue = 0
            self.bossHealth = Boss.firstFormHealth
            self.bossActive = false
            self.activeTransmission = nil
            self.transmissionInterference = false
            self.showingVictory = false
            self.showingGameOver = false
            self.showingMenu = false
            self.showingLeaderboard = false
            self.slotPickerMode = nil
            self.hasStarted = true
            self.showingPause = false
            self.showingIntro = true
            self.transmissionsAllowedAt = 0
            self.input.reset()
            self.input.push(.newGame)
        }) { draft in
            draft = fresh
        }
    }

    /// Starts a brand-new game in the chosen save file; the other files are
    /// left as they are.
    func startNewGame(inSlot slot: Int) {
        guard (1...SaveStore.slotCount).contains(slot) else { return }
        SaveStore.currentSlot = slot
        startNewGame()
    }

    /// Loads a save file from the title's slot picker and starts its run. The
    /// chosen file becomes the one later saves are written to.
    func loadGame(slot: Int) {
        guard (1...SaveStore.slotCount).contains(slot),
              let loaded = SaveStore.load(slot: slot),
              loaded.worldSeed != 0 else { return }
        SaveStore.currentSlot = slot
        awaitingWorldLoad = true
        transact(foldWorld: false, live: { _ in
            self.showingLeaderboard = false
            self.slotPickerMode = nil
            self.showingIntro = false
            self.showingVictory = false
            self.showingGameOver = false
            self.showingPause = false
            self.podBreaking = false
            self.activeTransmission = nil
            self.transmissionInterference = false
            self.activeBuilding = nil
            self.depth = 0
            self.depthTier = 0
            self.bossActive = false
            self.bossHealth = Boss.firstFormHealth
            self.fuel = self.maxFuel
            self.hull = self.maxHull
        }) { draft in
            draft = loaded
        }
        // The loaded file carries its own music and sound settings.
        isMusicMuted = loaded.musicMuted
        isSoundMuted = loaded.soundMuted
        musicVolume = loaded.musicVolume
        soundVolume = loaded.soundVolume
        AudioEngine.shared.isMusicMuted = loaded.musicMuted
        AudioEngine.shared.isSoundMuted = loaded.soundMuted
        AudioEngine.shared.musicVolume = loaded.musicVolume
        AudioEngine.shared.soundVolume = loaded.soundVolume
        AudioEngine.shared.setDrillTier(tier(.drill))
        // The scene swaps its mine over to the loaded save's tunnels next frame.
        input.reset()
        input.push(.loadWorld(seed: loaded.worldSeed, mined: loaded.minedTiles))
        beginGame()
    }

    /// The player comes back to a run they left: the scene waits on the pause
    /// card until they pick RESUME or go back to the title.
    func pauseRun() {
        guard isRunLive else { return }
        showingPause = true
        input.reset()
        objectWillChange.send()
    }

    /// RESUME puts the player back in the mine where they left off.
    func resumeRun() {
        guard showingPause else { return }
        showingPause = false
        objectWillChange.send()
    }

    /// BACK TO TITLE leaves the run and returns to the title menu.
    func leaveRun() {
        showingPause = false
        showingMenu = true
        input.reset()
        saveProgress()
    }

    /// The intro's mother ship has left the pod at the surface: the HUD comes
    /// in and, a moment later as in the original, so does Mr. Natas.
    func finishIntro() {
        guard showingIntro else { return }
        showingIntro = false
        transmissionsAllowedAt = Date().timeIntervalSinceReferenceDate + 1.1
        objectWillChange.send()
    }

    func saveProgress() {
        transact { _ in }
    }

    /// The floating save device at the surface saves the run when the pod
    /// comes alongside it.
    func saveAtDevice() {
        transact(status: "Save device: progress saved") { _ in }
        AudioEngine.shared.play(.purchase)
    }

    /// The scene's live mine state while a run is in progress, so a save taken
    /// mid-dive from the options card or as the app backgrounds keeps every
    /// tunnel cleared so far instead of the last surface snapshot.
    var liveWorld: (() -> (seed: UInt64, mined: [Int])?)?

    // MARK: Telemetry from the scene

    func reportDepth(_ depth: Double, atSurface: Bool) {
        var changed = false
        if abs(self.depth - depth) > 0.5 {
            self.depth = depth
            changed = true
        }
        if self.isAtSurface != atSurface {
            self.isAtSurface = atSurface
            changed = true
        }
        if changed { objectWillChange.send() }
    }

    func setBossHealth(_ value: Double) {
        bossHealth = max(0, min(Boss.trueFormHealth, value))
        bossActive = true
        objectWillChange.send()
    }

    func clearBoss() {
        let changed = bossActive || bossHealth != Boss.firstFormHealth
        bossActive = false
        bossHealth = Boss.firstFormHealth
        if changed { objectWillChange.send() }
    }

    // MARK: Haptics

    /// Plays one of the run's taps unless the sound is muted or a shop or any
    /// other overlay is covering the mine.
    func runTap(_ kind: RunHaptic) {
        guard isRunLive, !isSoundMuted else { return }
        Haptics.tap(kind)
    }

    // MARK: Status lines

    /// Sets the status line without publishing yet, so a transaction's status
    /// rides its one notification.
    private func setStatus(_ message: String) {
        statusToken += 1
        let token = statusToken
        statusMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.2) { [weak self] in
            guard let self, self.statusToken == token else { return }
            self.statusMessage = nil
            self.objectWillChange.send()
        }
    }

    func flash(_ message: String) {
        setStatus(message)
        objectWillChange.send()
    }

    // MARK: Title screens

    /// Opens or closes the title's leaderboard card, publishing the change.
    func showLeaderboard(_ show: Bool = true) {
        showingLeaderboard = show
        objectWillChange.send()
    }

    /// Opens the title's save-file slot picker, or closes it with nil.
    func showSlotPicker(_ mode: SlotPickerMode?) {
        slotPickerMode = mode
        objectWillChange.send()
    }

    // MARK: Cargo / fuel / hull mutations

    @discardableResult
    func collect(_ ore: OreKind) -> Bool {
        // The original treasures pay out at once and take no room in the cargo bay.
        if ore.isArtifact {
            // The pickup is written to disk by the next save point.
            transact(persist: false) { draft in
                draft.money += ore.value
                draft.totalEarned += ore.value
            }
            return true
        }
        guard cargoWeight + ore.weight <= cargoCapacity else {
            flash("Cargo bay full — \(ore.displayName) left behind")
            return false
        }
        transact(persist: false) { draft in
            draft.cargo[ore.rawValue, default: 0] += 1
        }
        return true
    }

    func consumeFuel(_ amount: Double) {
        guard amount > 0 else { return }
        let next = max(0, fuel - amount)
        guard next != fuel else { return }
        fuel = next
        objectWillChange.send()
    }

    func refillFuel(fraction: Double = 1.0) {
        let next = min(maxFuel, fuel + maxFuel * fraction)
        guard next != fuel else { return }
        fuel = next
        objectWillChange.send()
    }

    @discardableResult
    func damageHull(_ amount: Double) -> Bool {
        guard amount > 0 else { return false }
        hull = max(0, hull - amount)
        if hull <= 0 {
            runTap(.breach)
            if !endRun() { objectWillChange.send() }
            return true
        }
        objectWillChange.send()
        return false
    }

    /// The original kills the miner when the tank runs dry.
    func outOfFuel() {
        guard fuel <= 0, !showingGameOver else { return }
        setStatus("Out of fuel")
        if !endRun() { objectWillChange.send() }
    }

    /// Ends the run in one transaction: the breach value is kept for the card
    /// and the bay is emptied in the same update that logs the run and writes
    /// the current mine snapshot, so the card, the log and the save never drift.
    @discardableResult
    private func endRun() -> Bool {
        guard !showingGameOver, !podBreaking else { return false }
        input.reset()
        AudioEngine.shared.play(.explosion, volume: 1.0)
        lostCargoValue = cargoValue()
        podBreaking = true
        transact { draft in
            draft.cargo.removeAll()
            self.recordRun(in: &draft)
        }
        // Let the pod break up on screen before the breach card covers it.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
            guard let self, self.podBreaking else { return }
            self.podBreaking = false
            self.showingGameOver = true
            self.objectWillChange.send()
        }
        return true
    }

    // MARK: Transmissions

    func checkTransmission(depth: Double) {
        guard isRunLive,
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
                    // before the letters print.
                    AudioEngine.shared.play(.radioPing, volume: 0.6)
                }
                AudioEngine.shared.play(.transmission)
                objectWillChange.send()
                return
            }
        }
    }

    func dismissTransmission() {
        guard let transmission = activeTransmission else { return }
        activeTransmission = nil
        transmissionInterference = false
        let bonus = transmission.bonus
        if bonus > 0 {
            bonusPulse &+= 1
            // The popup rises at the pod in the mine as the original's does.
            input.push(.bonus(bonus))
        }
        // The call is only marked as seen as it closes, saved together with
        // whatever bonus it carries, so closing the app while the radio panel
        // is open cannot swallow the payout: the call reopens and pays once.
        transact { draft in
            if !draft.seenTransmissions.contains(transmission.id) {
                draft.seenTransmissions.append(transmission.id)
            }
            if bonus > 0 {
                // The original's intercom wires the bonus in as it closes: the
                // money lands in the account and the top-left earnings rise.
                draft.money += bonus
                draft.totalEarned += bonus
            }
        }
        if bonus > 0 { AudioEngine.shared.play(.purchase) }
    }

    // MARK: Consumables

    @discardableResult
    func useConsumable(_ kind: ConsumableKind) -> Bool {
        let owned = count(kind)
        guard owned > 0 else {
            flash("No \(kind.displayName) left — the Junk Shop sells them")
            return false
        }
        transact(persist: false) { draft in
            draft.consumables[kind.rawValue] = owned - 1
        }
        return true
    }

    @discardableResult
    func buy(_ kind: ConsumableKind) -> Bool {
        guard save.money >= kind.price else {
            flash("Not enough cash for \(kind.displayName)")
            return false
        }
        transact { draft in
            draft.money -= kind.price
            draft.consumables[kind.rawValue, default: 0] += 1
        }
        AudioEngine.shared.play(.purchase)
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
        transact(status: "Refuelled \(litreText(litres)) L for $\(price)", live: { _ in
            self.fuel += litres
        }) { draft in
            draft.money -= price
        }
        AudioEngine.shared.play(.refuel)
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
        transact(status: "Refuelled \(litreText(litres)) L for $\(price)", live: { _ in
            self.fuel += litres
        }) { draft in
            draft.money -= price
        }
        AudioEngine.shared.play(.refuel)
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
        transact(status: "Refuelled \(litreText(missing)) L for $\(price)", live: { _ in
            self.fuel = self.maxFuel
        }) { draft in
            draft.money -= price
        }
        AudioEngine.shared.play(.refuel)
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
        transact(status: "Hull repaired for $\(price)", live: { _ in
            self.hull = self.maxHull
        }) { draft in
            draft.money -= price
        }
        AudioEngine.shared.play(.repair)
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
        transact(status: "Hull repaired for $\(price)", live: { _ in
            self.hull = min(self.maxHull, self.hull + points)
        }) { draft in
            draft.money -= price
        }
        AudioEngine.shared.play(.repair)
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
        transact(status: "Cargo sold for $\(total)") { draft in
            draft.money += total
            draft.totalEarned += total
            draft.cargo.removeAll()
        }
        AudioEngine.shared.play(.sale)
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
        transact(status: "\(category.displayName): \(category.name(forTier: target))", live: { draft in
            switch category {
            case .fuelTank:
                self.fuel = UpgradeCategory.fuelTank.value(forTier: draft.tiers[category.rawValue] ?? 0)
            case .hull:
                self.hull = UpgradeCategory.hull.value(forTier: draft.tiers[category.rawValue] ?? 0)
            default:
                break
            }
        }) { draft in
            draft.money -= price
            draft.tiers[category.rawValue] = target
        }
        if category == .drill { AudioEngine.shared.setDrillTier(target) }
        AudioEngine.shared.play(.upgrade)
        return true
    }

    // MARK: Scene coordination

    var hasSavedGame: Bool { save.worldSeed != 0 }

    func setNearBuilding(_ kind: BuildingKind?) {
        if nearBuilding != kind {
            nearBuilding = kind
            objectWillChange.send()
        }
    }

    /// Records the depth readouts, and says true the moment the run passes
    /// the best depth recorded before it, so the scene can pop NEW DEPTH.
    @discardableResult
    func updateDepth(_ depth: Double, atSurface: Bool) -> Bool {
        var visibleChanged = false
        if abs(self.depth - depth) > 0.5 {
            self.depth = depth
            visibleChanged = true
        }
        if isAtSurface != atSurface {
            isAtSurface = atSurface
            visibleChanged = true
        }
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
                visibleChanged = true
            }
        }
        let deeper = depth > save.maxDepth
        let passedRecord = !atSurface && !recordBroken && depth > recordDepth
        if visibleChanged || deeper {
            // The run record is in-memory only: it is written by the next save.
            transact(persist: false) { draft in
                if depth > draft.maxDepth { draft.maxDepth = depth }
            }
        }
        guard passedRecord else { return false }
        recordBroken = true
        return true
    }

    func storeWorld(seed: UInt64, mined: [Int]) {
        transact(foldWorld: false) { draft in
            draft.worldSeed = seed
            draft.minedTiles = mined
        }
    }

    func addFuel(_ amount: Double) {
        let next = min(maxFuel, fuel + amount)
        guard next != fuel else { return }
        fuel = next
        objectWillChange.send()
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
        objectWillChange.send()
    }

    /// Back to the surface after a breach (cargo lost) or a victory (cargo kept).
    func respawn(loseCargo: Bool) {
        lostCargoValue = 0
        runDepth = 0
        depthTier = 0
        recordBroken = false
        showingGameOver = false
        showingVictory = false
        podBreaking = false
        activeTransmission = nil
        transmissionInterference = false
        input.reset()
        input.push(.respawn)
        if activeBuilding != nil { activeBuilding = nil }
        transact(live: { draft in
            self.runStartEarned = draft.totalEarned
            self.recordDepth = draft.maxDepth
            self.fuel = UpgradeCategory.fuelTank.value(forTier: draft.tiers[UpgradeCategory.fuelTank.rawValue] ?? 0)
            self.hull = UpgradeCategory.hull.value(forTier: draft.tiers[UpgradeCategory.hull.rawValue] ?? 0)
        }) { draft in
            if loseCargo {
                // The breach already emptied the cargo bay and logged the run as
                // it happened; clearing again only keeps the return idempotent.
                draft.cargo.removeAll()
            }
        }
    }

    // MARK: Victory

    func defeatBoss(bounty: Int) {
        guard !showingVictory else { return }
        showingVictory = true
        input.reset()
        transact(live: { draft in
            self.runDepth = 0
            self.runStartEarned = draft.totalEarned
            self.recordDepth = draft.maxDepth
            self.recordBroken = false
        }) { draft in
            draft.money += bounty
            draft.totalEarned += bounty
            draft.defeatedBoss = true
            // The victory card ends the run; the log keeps its deepest depth
            // and what it earned.
            self.recordRun(in: &draft)
        }
        AudioEngine.shared.play(.victory)
    }

    /// Writes the run just ended into the title screen's log of the last
    /// runs, newest first, keeping only the last three.
    private func recordRun(in draft: inout SaveData) {
        let earned = max(0, draft.totalEarned - runStartEarned)
        draft.recentRuns.insert(RunRecord(depth: runDepth, earned: earned), at: 0)
        if draft.recentRuns.count > 3 {
            draft.recentRuns.removeLast(draft.recentRuns.count - 3)
        }
    }
}
