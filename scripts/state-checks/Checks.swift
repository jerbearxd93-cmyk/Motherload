//
//  Checks.swift
//  Headless state checks
//
//  Regression checks for the one transactional state path: buying, breaches,
//  bonuses and reloading all go through GameViewModel against a temporary
//  save file, with one publish and one write per transaction.
//

import Foundation
import Combine

private final class PublishCounter {
    private var cancellable: AnyCancellable?
    private(set) var count = 0

    init(_ model: GameViewModel) {
        cancellable = model.objectWillChange.sink { [weak self] _ in
            self?.count += 1
        }
    }

    func reset() {
        count = 0
    }
}

private final class Reporter {
    var failures = 0

    func expect(_ condition: Bool, _ message: String, line: Int = #line) {
        if !condition {
            failures += 1
            print("FAIL line \(line): \(message)")
        }
    }
}

private func tempSaveURL() -> URL {
    let dir = URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        .appendingPathComponent("motherload-state-checks", isDirectory: true)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    return dir.appendingPathComponent("save-\(UUID().uuidString).json")
}

private func makeModel(_ configure: (inout SaveData) -> Void = { _ in }) -> GameViewModel {
    SaveStore.fileURL = tempSaveURL()
    SaveStore.clear()
    var seed = SaveData()
    configure(&seed)
    SaveStore.save(seed)
    return GameViewModel()
}

func runStateChecks() -> Bool {
    let r = Reporter()

    checkBuying(r)
    checkBreach(r)
    checkBonuses(r)
    checkReloading(r)
    checkSaveFormat(r)
    checkRunLive(r)

    if r.failures > 0 {
        print("\(r.failures) state check(s) failed")
        return false
    }
    print("All headless state checks passed")
    return true
}

// MARK: - Buying

private func checkBuying(_ r: Reporter) {
    let model = makeModel { seed in
        seed.money = 100_000
        seed.worldSeed = 9_001
        seed.minedTiles = [12, 34]
    }
    model.beginGame()
    r.expect(model.fuel == model.maxFuel, "beginGame fills an empty fuel tank")
    r.expect(model.hull == model.maxHull, "beginGame fills an empty hull")
    let counter = PublishCounter(model)

    // A consumable purchase is one transaction: money, cargo bay stock, the
    // disk save and one publish all agree at once.
    AudioEngine.shared.resetLog()
    counter.reset()
    r.expect(model.buy(.dynamite), "buy dynamite succeeds with cash")
    r.expect(model.money == 98_000, "dynamite costs $2,000")
    r.expect(model.count(.dynamite) == 1, "dynamite lands in the inventory")
    r.expect(counter.count == 1, "buy publishes once")
    let afterConsumable = SaveStore.load()
    r.expect(afterConsumable?.money == 98_000, "buy writes the money to disk")
    r.expect(afterConsumable?.consumables["dynamite"] == 1, "buy writes the inventory to disk")
    r.expect(afterConsumable?.worldSeed == 9_001, "buy keeps the mine snapshot")

    // A failed purchase only flashes its message, with one publish and no save change.
    counter.reset()
    r.expect(!model.buyUpgrade(.drill, to: 6), "an unaffordable upgrade fails")
    r.expect(model.money == 98_000, "failed buy leaves money alone")
    r.expect(model.tier(.drill) == 0, "failed buy leaves the fitted drill alone")
    r.expect(counter.count == 1, "failed buy publishes once")
    r.expect(SaveStore.load()?.money == 98_000, "failed buy leaves the save alone")

    // Upgrades price, fit, persist and update the live parts in one transaction.
    counter.reset()
    r.expect(model.buyUpgrade(.drill), "drill upgrade succeeds")
    r.expect(model.money == 97_250, "drill tier 1 costs $750")
    r.expect(model.tier(.drill) == 1, "drill tier is fitted")
    r.expect(AudioEngine.shared.drillTier == 1, "the audio engine follows the fitted drill")
    r.expect(counter.count == 1, "upgrade purchase publishes once")
    r.expect(SaveStore.load()?.tiers["drill"] == 1, "upgrade writes the tier to disk")

    // Fuel: money goes down, the tank goes up, the status line is set and the
    // purchase publishes once.
    model.consumeFuel(4)
    r.expect(abs(model.fuel - 6) < 0.001, "fuel burns down to 6 L")
    counter.reset()
    r.expect(model.buyFuel(dollars: 4), "buying 4 dollars of fuel succeeds")
    r.expect(model.money == 97_246, "4 litres cost $4")
    r.expect(abs(model.fuel - 10) < 0.001, "the tank tops back to 10 L")
    r.expect(model.statusMessage == "Refuelled 4 L for $4", "the refuel status matches the litres")
    r.expect(counter.count == 1, "fuel purchase publishes once")
    r.expect(SaveStore.load()?.money == 97_246, "fuel purchase writes the money to disk")

    counter.reset()
    r.expect(!model.buyFuel(dollars: 5), "a full tank refuses fuel")
    r.expect(model.statusMessage == "Tank is already full", "full tank status is shown")
    r.expect(counter.count == 1, "refused fuel purchase publishes once")
    r.expect(model.money == 97_246, "refused fuel leaves money alone")

    // Hull repair: the tank and the account move together in one transaction.
    model.damageHull(4)
    r.expect(abs(model.hull - 6) < 0.001, "damage lowers the hull")
    counter.reset()
    r.expect(model.repairHull(dollars: 60), "$60 repairs 4 hull points")
    r.expect(abs(model.hull - 10) < 0.001, "hull repair fills the hull")
    r.expect(model.money == 97_186, "hull repair charges $60")
    r.expect(model.statusMessage == "Hull repaired for $60", "hull repair status is shown")
    r.expect(counter.count == 1, "hull repair publishes once")
    r.expect(SaveStore.load()?.money == 97_186, "hull repair writes the money to disk")

    // Collecting cargo and selling it: the pickup is in memory for the next save
    // point, the sale moves cargo to money in one persisted transaction.
    counter.reset()
    r.expect(model.collect(.ironium), "ironium fits the cargo bay")
    r.expect(model.save.cargo["ironium"] == 1, "ironium is in the cargo bay")
    r.expect(counter.count == 1, "ore pickup publishes once")
    counter.reset()
    model.saveProgress()
    r.expect(counter.count == 1, "saveProgress publishes once")
    r.expect(SaveStore.load()?.cargo["ironium"] == 1, "saveProgress writes the pickup to disk")

    counter.reset()
    let sold = model.sellCargo()
    r.expect(sold == 30, "ironium sells for $30")
    r.expect(model.money == 97_216, "sale adds the cargo value to the account")
    r.expect(model.save.totalEarned == 30, "sale counts toward total earnings")
    r.expect(model.save.cargo.isEmpty, "sale empties the cargo bay")
    r.expect(model.statusMessage == "Cargo sold for $30", "sale status is shown")
    r.expect(counter.count == 1, "sale publishes once")
    let afterSale = SaveStore.load()
    r.expect(afterSale?.money == 97_216, "sale writes the money to disk")
    r.expect(afterSale?.cargo.isEmpty == true, "sale writes the empty bay to disk")

    // Reload the whole account, cargo, upgrades and inventory.
    let reloaded = GameViewModel()
    r.expect(reloaded.money == model.money, "reload keeps the money")
    r.expect(reloaded.tier(.drill) == 1, "reload keeps the fitted drill")
    r.expect(reloaded.count(.dynamite) == 1, "reload keeps the dynamite")
    r.expect(reloaded.save.totalEarned == 30, "reload keeps total earnings")
    r.expect(reloaded.save.cargo.isEmpty, "reload keeps the sold cargo bay empty")
    r.expect(reloaded.save.worldSeed == 9_001, "reload keeps the mine seed")
    r.expect(reloaded.save.minedTiles == [12, 34], "reload keeps the cleared tiles")
}

private func poorCount(_ counter: PublishCounter) -> Bool {
    counter.count == 1
}

// MARK: - Breaches

private func checkBreach(_ r: Reporter) {
    let model = makeModel { seed in
        seed.money = 500
        seed.totalEarned = 500
        seed.worldSeed = 111
        seed.minedTiles = [1]
    }
    model.beginGame()
    r.expect(model.collect(.ironium), "ironium collected before breach")
    r.expect(model.collect(.goldium), "goldium collected before breach")
    r.expect(model.collect(.treasure), "treasure artifact pays out at once")
    r.expect(model.money == 13_000, "artifact pays its $12,500 value")
    r.expect(model.save.totalEarned == 13_000, "artifact counts toward total earnings")
    model.updateDepth(2_500, atSurface: false)
    model.liveWorld = { (seed: 777, mined: [5, 6, 7, 8]) }

    let counter = PublishCounter(model)
    counter.reset()
    r.expect(model.damageHull(100), "a fatal hit ends the run")
    r.expect(abs(model.hull) < 0.001, "the hull is empty")
    r.expect(model.lostCargoValue == 280, "the breach card keeps the cargo value")
    r.expect(model.save.cargo.isEmpty, "the breach empties the cargo bay at once")
    r.expect(model.save.recentRuns.count == 1, "the run is logged once")
    r.expect(model.save.recentRuns.first?.depth == 2_500, "the log records the deepest depth")
    r.expect(model.save.recentRuns.first?.earned == 12_500, "the log records what the run earned")
    r.expect(counter.count == 1, "the breach publishes once")

    // The breach save was written at once, with the emptied bay, the run log
    // and the live mid-dive mine snapshot all in the same file.
    let afterBreach = SaveStore.load()
    r.expect(afterBreach?.cargo.isEmpty == true, "breach writes the emptied bay")
    r.expect(afterBreach?.recentRuns.count == 1, "breach writes the run log")
    r.expect(afterBreach?.recentRuns.first?.earned == 12_500, "breach writes the earned amount")
    r.expect(afterBreach?.worldSeed == 777, "breach writes the live mine seed")
    r.expect(afterBreach?.minedTiles == [5, 6, 7, 8], "breach writes the live cleared tiles")
    r.expect(afterBreach?.maxDepth == 2_500, "breach writes the run's deepest depth")

    // Quitting and reopening on the breach card keeps the cargo lost and does
    // not record the run a second time.
    let reopened = GameViewModel()
    r.expect(reopened.save.cargo.isEmpty, "reopening after a breach does not restore cargo")
    r.expect(reopened.save.recentRuns.count == 1, "reopening keeps one log entry")
    r.expect(reopened.save.worldSeed == 777, "reopening keeps the live mine seed")
    r.expect(reopened.save.minedTiles == [5, 6, 7, 8], "reopening keeps the live tunnels")

    let reopenCounter = PublishCounter(reopened)
    reopened.respawn(loseCargo: true)
    r.expect(reopened.save.cargo.isEmpty, "respawning after a breach keeps the bay empty")
    r.expect(reopened.save.recentRuns.count == 1, "respawning does not log the run twice")
    r.expect(reopenCounter.count == 1, "respawn publishes once")
    r.expect(SaveStore.load()?.recentRuns.count == 1, "respawn writes the one log entry")
    r.expect(SaveStore.load()?.worldSeed == 777, "respawn keeps the live mine seed")

    // Respawning the live model after the same breach stays idempotent too.
    counter.reset()
    model.respawn(loseCargo: true)
    r.expect(model.save.cargo.isEmpty, "live respawn keeps the bay empty")
    r.expect(model.save.recentRuns.count == 1, "live respawn keeps one log entry")
    r.expect(counter.count == 1, "live respawn publishes once")
    r.expect(SaveStore.load()?.recentRuns.count == 1, "live respawn keeps the disk log at one")
}

// MARK: - Bonuses

private func checkBonuses(_ r: Reporter) {
    let model = makeModel { seed in
        seed.money = 1_000
        seed.totalEarned = 1_000
        seed.seenTransmissions = [0]
        seed.worldSeed = 111
        seed.minedTiles = [1]
    }
    model.beginGame()
    model.liveWorld = { (seed: 4_242, mined: [9]) }
    let counter = PublishCounter(model)

    // Opening the bonus call does not mark it seen or pay it yet: closing the
    // app while the radio is open leaves the payout pending on disk.
    counter.reset()
    model.checkTransmission(depth: 500)
    r.expect(model.activeTransmission?.id == 1, "the 500 ft bonus call opens")
    r.expect(counter.count == 1, "opening a transmission publishes once")
    let whileOpen = SaveStore.load()
    r.expect(whileOpen?.seenTransmissions == [0], "an open call is not saved as seen")
    r.expect(whileOpen?.money == 1_000, "an open call is not paid yet")

    // Reopening the game while the call is still open shows the same call again.
    let reopened = GameViewModel()
    r.expect(reopened.money == 1_000, "reopened game keeps the unpaid balance")
    r.expect(reopened.save.seenTransmissions == [0], "reopened game keeps the call pending")
    reopened.beginGame()
    reopened.checkTransmission(depth: 500)
    r.expect(reopened.activeTransmission?.id == 1, "the pending bonus call reopens")

    // Closing the call marks it seen, pays it once and writes both with the live world.
    let reopenCounter = PublishCounter(reopened)
    reopened.liveWorld = { (seed: 4_242, mined: [9]) }
    reopenCounter.reset()
    reopened.dismissTransmission()
    r.expect(reopened.activeTransmission == nil, "closing clears the active call")
    r.expect(reopened.money == 2_000, "the $1,000 bonus lands in the account")
    r.expect(reopened.save.totalEarned == 2_000, "the bonus counts toward total earnings")
    r.expect(reopened.save.seenTransmissions == [0, 1], "the closed call is marked seen")
    r.expect(reopened.bonusPulse == 1, "the bonus pulses the HUD money")
    r.expect(reopenCounter.count == 1, "closing a bonus call publishes once")
    let afterBonus = SaveStore.load()
    r.expect(afterBonus?.money == 2_000, "the bonus is written to disk")
    r.expect(afterBonus?.totalEarned == 2_000, "the bonus earnings are written to disk")
    r.expect(afterBonus?.seenTransmissions == [0, 1], "the seen call is written to disk")
    r.expect(afterBonus?.worldSeed == 4_242, "the bonus save carries the live mine seed")
    r.expect(afterBonus?.minedTiles == [9], "the bonus save carries the live cleared tiles")

    // Closing again pays nothing and publishes nothing.
    reopenCounter.reset()
    reopened.dismissTransmission()
    r.expect(reopened.money == 2_000, "a second close pays nothing")
    r.expect(reopenCounter.count == 0, "a second close publishes nothing")

    // Reloading cannot pay the same call again.
    let reloaded = GameViewModel()
    reloaded.beginGame()
    reloaded.checkTransmission(depth: 500)
    r.expect(reloaded.activeTransmission == nil, "a paid call does not reopen after reload")
    r.expect(reloaded.money == 2_000, "reload keeps the paid bonus once")

    // A call with no bonus also marks itself seen in one persisted transaction.
    let plainCall = makeModel { seed in
        seed.money = 500
        seed.seenTransmissions = [0, 1, 2]
    }
    plainCall.beginGame()
    plainCall.checkTransmission(depth: 2_000)
    r.expect(plainCall.activeTransmission?.id == 3, "the 1,750 ft call opens at 2,000 ft")
    let plainCounter = PublishCounter(plainCall)
    plainCounter.reset()
    plainCall.dismissTransmission()
    r.expect(plainCall.money == 500, "a call with no bonus pays nothing")
    r.expect(plainCall.save.seenTransmissions == [0, 1, 2, 3], "the plain call is marked seen")
    r.expect(plainCall.bonusPulse == 0, "a call with no bonus does not pulse money")
    r.expect(plainCounter.count == 1, "closing a plain call publishes once")
    r.expect(SaveStore.load()?.seenTransmissions == [0, 1, 2, 3], "the plain call is written to disk")
}

// MARK: - Reloading

private func checkReloading(_ r: Reporter) {
    var seed = SaveData()
    seed.money = 12_345
    seed.tiers = ["drill": 2, "cargoBay": 1]
    seed.consumables = ["reserveFuel": 3]
    seed.cargo = ["ruby": 2]
    seed.maxDepth = 4_321.5
    seed.recentRuns = [RunRecord(depth: 321, earned: 99)]
    seed.seenTransmissions = [0, 1]
    seed.defeatedBoss = true
    seed.totalEarned = 55_555
    seed.runs = 4
    seed.musicMuted = true
    seed.soundMuted = false
    seed.musicVolume = 0.4
    seed.soundVolume = 0.7
    seed.worldSeed = 888
    seed.minedTiles = [1, 2, 3]

    let model = makeModel { save in
        save = seed
    }
    r.expect(model.money == 12_345, "reload restores money")
    r.expect(model.tier(.drill) == 2, "reload restores upgrades")
    r.expect(model.count(.reserveFuel) == 3, "reload restores consumables")
    r.expect(model.save.cargo["ruby"] == 2, "reload restores cargo")
    r.expect(model.maxDepth == 4_321.5, "reload restores the deepest depth")
    r.expect(model.save.recentRuns == [RunRecord(depth: 321, earned: 99)], "reload restores the run log")
    r.expect(model.save.seenTransmissions == [0, 1], "reload restores seen transmissions")
    r.expect(model.save.defeatedBoss, "reload restores the defeated boss")
    r.expect(model.save.totalEarned == 55_555, "reload restores total earnings")
    r.expect(model.save.runs == 4, "reload restores the run count")
    r.expect(model.save.worldSeed == 888, "reload restores the mine seed")
    r.expect(model.save.minedTiles == [1, 2, 3], "reload restores the cleared tiles")
    r.expect(model.isMusicMuted && !model.isSoundMuted, "reload restores the sound switches")
    r.expect(abs(model.musicVolume - 0.4) < 0.001, "reload restores the music volume")
    r.expect(abs(model.soundVolume - 0.7) < 0.001, "reload restores the sound volume")

    // A mid-dive save folds the live mine snapshot into the same file as the
    // account, cargo and upgrades, and publishes once.
    model.liveWorld = { (seed: 555, mined: [10, 11, 12, 13]) }
    let counter = PublishCounter(model)
    counter.reset()
    model.saveProgress()
    r.expect(counter.count == 1, "saveProgress publishes once")
    let midDive = SaveStore.load()
    r.expect(midDive?.worldSeed == 555, "mid-dive save writes the live seed")
    r.expect(midDive?.minedTiles == [10, 11, 12, 13], "mid-dive save writes every live cleared tile")
    r.expect(midDive?.money == 12_345, "mid-dive save keeps money")
    r.expect(midDive?.cargo["ruby"] == 2, "mid-dive save keeps cargo")
    r.expect(midDive?.tiers["drill"] == 2, "mid-dive save keeps upgrades")

    let reloaded = GameViewModel()
    r.expect(reloaded.save.worldSeed == 555, "reloading the mid-dive save keeps the live seed")
    r.expect(reloaded.save.minedTiles == [10, 11, 12, 13], "reloading the mid-dive save keeps every tunnel")
    r.expect(reloaded.money == 12_345, "reloading the mid-dive save keeps money")
    r.expect(reloaded.save.cargo["ruby"] == 2, "reloading the mid-dive save keeps cargo")
    r.expect(reloaded.tier(.drill) == 2, "reloading the mid-dive save keeps upgrades")

    // The save device writes through the same transaction, with its status
    // line and live mine snapshot on one publish.
    counter.reset()
    model.saveAtDevice()
    r.expect(counter.count == 1, "saveAtDevice publishes once")
    r.expect(model.statusMessage == "Save device: progress saved", "saveAtDevice sets the status line")
    r.expect(SaveStore.load()?.worldSeed == 555, "saveAtDevice writes the live mine snapshot")
    r.expect(AudioEngine.shared.played.last == .purchase, "saveAtDevice plays the confirmation sound")

    // storeWorld is one persisted transaction too.
    counter.reset()
    model.storeWorld(seed: 42, mined: [7, 8])
    r.expect(counter.count == 1, "storeWorld publishes once")
    r.expect(SaveStore.load()?.worldSeed == 42, "storeWorld writes the seed")
    r.expect(SaveStore.load()?.minedTiles == [7, 8], "storeWorld writes the cleared tiles")

    // Audio settings are written through the same save writer.
    model.musicVolume = 0.25
    r.expect(abs((SaveStore.load()?.musicVolume ?? -1) - 0.25) < 0.001, "volume change writes the save")

    // The new game reset uses the same transaction to replace the whole save.
    counter.reset()
    model.startNewGame()
    r.expect(model.money == 0, "new game clears money")
    r.expect(model.save.cargo.isEmpty, "new game clears cargo")
    r.expect(model.save.tiers.isEmpty, "new game clears upgrades")
    r.expect(model.save.recentRuns.isEmpty, "new game clears the run log")
    r.expect(model.save.worldSeed == 0, "new game clears the mine seed")
    r.expect(SaveStore.load()?.money == 0, "new game writes the fresh save")
    r.expect(abs(model.fuel - model.maxFuel) < 0.001, "new game starts with a full tank")
    r.expect(counter.count == 1, "new game publishes its fresh state once")
    r.expect(SaveStore.load()?.tiers.isEmpty == true, "new game writes the fresh save to disk")
}

// MARK: - Save format

private func checkSaveFormat(_ r: Reporter) {
    // A save from before the packed mine record still loads its listed tiles.
    SaveStore.fileURL = tempSaveURL()
    SaveStore.flush()
    let legacy = #"{"version":2,"money":42,"worldSeed":321,"minedTiles":[1,2,3]}"#
    try? Data(legacy.utf8).write(to: SaveStore.fileURL, options: .atomic)
    let loaded = SaveStore.load()
    r.expect(loaded?.money == 42, "legacy save keeps its money")
    r.expect(loaded?.worldSeed == 321, "legacy save keeps its mine seed")
    r.expect(loaded?.minedTiles == [1, 2, 3], "legacy save keeps its listed tunnels")

    // A heavily dug mine writes a small, single-line file with a packed mine
    // record, and reloads each of its cleared tiles exactly.
    SaveStore.fileURL = tempSaveURL()
    SaveStore.clear()
    var save = SaveData()
    save.money = 1_234
    save.worldSeed = 456
    save.minedTiles = Array(0..<(World.cols * World.rows)).filter { $0 % 3 != 0 }
    SaveStore.save(save)
    SaveStore.flush()
    let reloaded = SaveStore.load()
    r.expect(reloaded?.minedTiles == save.minedTiles, "packed mine round-trips every cleared tile")
    if let data = try? Data(contentsOf: SaveStore.fileURL),
       let text = String(data: data, encoding: .utf8) {
        r.expect(data.count < 8_192, "saving a fully dug mine stays under 8 KB")
        r.expect(text.contains("\"minedBits\""), "the save stores the packed mine record")
        r.expect(!text.contains("\"minedTiles\""), "the save leaves out the long tile list")
        r.expect(!text.contains("\n"), "the save is written compactly on one line")
    } else {
        r.expect(false, "the save file can be read back")
    }
}

// MARK: - Live run

private func checkRunLive(_ r: Reporter) {
    let model = makeModel { seed in
        seed.seenTransmissions = [0]
    }
    r.expect(!model.isRunLive, "the run is not live behind the menu")
    model.beginGame()
    r.expect(model.isRunLive, "the run is live once the game begins")

    // Every screen that can cover the mine stops the run.
    let overlays: [(String, () -> Void)] = [
        ("the intro", { model.showingIntro = true }),
        ("the menu", { model.showingMenu = true }),
        ("a shop", { model.activeBuilding = .fuelStation }),
        ("a radio call", { model.activeTransmission = Transmissions.all[1] }),
        ("the inventory", { model.showingInventory = true }),
        ("the help screen", { model.showingHelp = true }),
        ("the options screen", { model.showingOptions = true }),
        ("the pause card", { model.showingPause = true }),
        ("the victory card", { model.showingVictory = true }),
        ("the game over card", { model.showingGameOver = true }),
        ("the pod breaking", { model.podBreaking = true }),
    ]
    for (name, cover) in overlays {
        cover()
        r.expect(!model.isRunLive, "\(name) stops the run being live")
        model.showingIntro = false
        model.showingMenu = false
        model.activeBuilding = nil
        model.activeTransmission = nil
        model.showingInventory = false
        model.showingHelp = false
        model.showingOptions = false
        model.showingPause = false
        model.showingVictory = false
        model.showingGameOver = false
        model.podBreaking = false
    }
    r.expect(model.isRunLive, "the run is live again once every screen closes")

    // A radio call cannot open while another screen covers the mine.
    model.showingInventory = true
    model.checkTransmission(depth: 500)
    r.expect(model.activeTransmission == nil, "no radio call opens under an overlay")
    model.showingInventory = false
    model.checkTransmission(depth: 500)
    r.expect(model.activeTransmission?.id == 1, "the radio call opens once the mine is live")
    r.expect(!model.isRunLive, "the open radio call stops the run being live")
}
