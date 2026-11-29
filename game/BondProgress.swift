//
//  BondProgress.swift
//  game
//
//  The bond (relationship) between the player and the cat, shown in CatDetailView.
//  Three missions make it grow:
//    - Walking: total km walked. The iPhone counts walking all day, even when the game is closed.
//    - Memories: total AR photos ever taken (deleting a photo does NOT lower it).
//    - Food: how many different foods are in the 食物圖鑑 (FoodDexStore in FoodRecognizer.swift).
//      Only the last stage (不可缺失) needs it: the player must collect ALL the foods.
//  Each side has its own targets (5 → 15 → 40 → 100 km, 15 → 30 → 60 → 100 photos, all foods) and moves ahead on its own.
//  A nickname (陌生 → 有好感 → 伙伴 → 你的最愛 → 不可缺失) unlocks only when ALL three sides reached that stage.
//
//  The iPhone keeps about the last 7 days of walking, so open the cat panel at least once a week,
//  or the older days can't be counted any more.
//

import Foundation   // UserDefaults, Date, Calendar, DispatchQueue
import CoreMotion   // CMPedometer: the walking distance the iPhone records
import Observation  // @Observable

// One stage: its nickname and the totals the three missions need
struct BondStage {
    let nickname: String   // e.g. "有好感"
    let walkingKm: Double  // total km walked needed for this stage
    let memories: Int      // total photos taken needed for this stage
    let foods: Int         // different foods collected in the 食物圖鑑 needed for this stage (0 = not needed)
}

// All the numbers in one place, easy to change (targets must go up from stage to stage)
enum BondTuning {
    // Every food in the 食物圖鑑 (24 now). Counted from the list itself, so if foods are added, "all" grows too.
    static let allFoods: Int = FoodDexStore.catalog.count

    static let stages: [BondStage] = [
        BondStage(nickname: "陌生", walkingKm: 0, memories: 0, foods: 0),        // stage 0: where everyone starts
        BondStage(nickname: "有好感", walkingKm: 5, memories: 15, foods: 0),    // stage 1
        BondStage(nickname: "伙伴", walkingKm: 15, memories: 30, foods: 0),      // stage 2
        BondStage(nickname: "你的最愛", walkingKm: 40, memories: 60, foods: 0),  // stage 3
        BondStage(nickname: "不可缺失", walkingKm: 100, memories: 100, foods: BondTuning.allFoods)   // stage 4 (the last one): ALL foods too
    ]
    static let walkHistoryDays: Double = 7  // the iPhone keeps about 7 days of walking data
}

// The totals of the three missions, and which stage / nickname they reach
@Observable
final class BondProgress {
    private(set) var walkedKm: Double = 0   // total km walked since counting started
    private(set) var memories: Int = 0      // total photos ever taken
    private(set) var foods: Int = 0         // different foods collected in the 食物圖鑑 (FoodRecognizer.swift)

    private let pedometer = CMPedometer()   // asks the iPhone for walking data
    private var isCountingWalk = false      // true while asking, so the same walk isn't added twice

    // Where the totals are saved on the iPhone (UserDefaults), written once so a typo can't split one value into two
    private enum Key {
        static let walkedMeters = "bond.walkedMeters"          // Double: total metres walked
        static let walkCountedUntil = "bond.walkCountedUntil"  // Date: walking is counted up to this moment
        static let memoriesTaken = "bond.memoriesTaken"        // Int: photos ever taken
        static let celebratedStage = "bond.celebratedStage"    // Int: highest stage already announced
    }

    init() {
        let savedMeters = UserDefaults.standard.double(forKey: Key.walkedMeters)  // saved total (0 if never saved)
        walkedKm = savedMeters / 1000                                              // metres → km
        memories = BondProgress.loadMemories()                                     // photos ever taken
        foods = FoodDexStore.shared.unlockedTotalCount                             // foods in the 食物圖鑑 (saved by FoodDexStore itself)
    }

    // ── Stages ──────────────────────────────────────────────

    // Highest stage whose walking target is reached (0 = none yet)
    var walkingStage: Int {
        var reached = 0                                                  // stage 0 needs nothing
        for index in 0..<BondTuning.stages.count {                       // every stage, in order
            if walkedKm >= BondTuning.stages[index].walkingKm {          // walked enough for this stage?
                reached = index                                          // yes → this stage is reached
            }
        }
        return reached
    }

    // Highest stage whose memories target is reached (0 = none yet)
    var memoriesStage: Int {
        var reached = 0                                                  // stage 0 needs nothing
        for index in 0..<BondTuning.stages.count {                       // every stage, in order
            if memories >= BondTuning.stages[index].memories {           // enough photos for this stage?
                reached = index                                          // yes → this stage is reached
            }
        }
        return reached
    }

    // Highest stage whose food target is reached. Stages 0–3 need no food, so this is at least 3;
    // it becomes 4 only when every food in the 食物圖鑑 is collected.
    var foodsStage: Int {
        var reached = 0                                                  // stage 0 needs nothing
        for index in 0..<BondTuning.stages.count {                       // every stage, in order
            if foods >= BondTuning.stages[index].foods {                 // collected enough foods for this stage?
                reached = index                                          // yes → this stage is reached
            }
        }
        return reached
    }

    // The bond stage: ALL three sides must be done, so it's the lowest of the three
    var bondStage: Int {
        return min(walkingStage, memoriesStage, foodsStage)
    }

    // The nickname of the bond stage, e.g. "陌生"
    var nickname: String {
        return BondTuning.stages[bondStage].nickname
    }

    // The stage of the next nickname (nil = already the last one)
    var nextStage: BondStage? {
        let nextIndex = bondStage + 1                                    // one stage higher
        if nextIndex < BondTuning.stages.count {                         // does it exist?
            return BondTuning.stages[nextIndex]
        } else {
            return nil                                                   // no → already the highest
        }
    }

    // The walking side's next target in km. Each side moves ahead on its own. (nil = all done)
    var nextWalkingTarget: Double? {
        let nextIndex = walkingStage + 1                                 // the walking side's next stage
        if nextIndex < BondTuning.stages.count {                         // does it exist?
            return BondTuning.stages[nextIndex].walkingKm
        } else {
            return nil                                                   // no → every walking target done
        }
    }

    // The memories side's next target. Each side moves ahead on its own. (nil = all done)
    var nextMemoriesTarget: Int? {
        let nextIndex = memoriesStage + 1                                // the memories side's next stage
        if nextIndex < BondTuning.stages.count {                         // does it exist?
            return BondTuning.stages[nextIndex].memories
        } else {
            return nil                                                   // no → every memories target done
        }
    }

    // The food side's next target (how many different foods). (nil = all done)
    var nextFoodsTarget: Int? {
        let nextIndex = foodsStage + 1                                   // the food side's next stage
        if nextIndex < BondTuning.stages.count {                         // does it exist?
            return BondTuning.stages[nextIndex].foods
        } else {
            return nil                                                   // no → every food collected
        }
    }

    // ── Refresh / unlock ────────────────────────────────────

    // Call when the cat panel opens: re-read the photo and food counts, and add the walking since last time
    func refresh() {
        memories = BondProgress.loadMemories()   // photos ever taken (may have grown)
        foods = FoodDexStore.shared.unlockedTotalCount   // foods in the 食物圖鑑 (may have grown in AR)
        countNewWalking()                        // ask the iPhone for the walking since last time
    }

    // Returns the nickname the first time a higher stage is reached (only once per stage); otherwise nil
    func takeNewUnlock() -> String? {
        let defaults = UserDefaults.standard
        let celebrated = defaults.integer(forKey: Key.celebratedStage)  // highest stage already announced (0 = none)
        if bondStage > celebrated {                                     // reached a higher stage?
            defaults.set(bondStage, forKey: Key.celebratedStage)        // remember it, so it's announced only once
            return nickname                                             // e.g. "有好感"
        } else {
            return nil                                                  // nothing new
        }
    }

    // ── Memories (photos ever taken) ────────────────────────

    // The saved count. The very first time, start from the photos already in the album.
    private static func loadMemories() -> Int {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: Key.memoriesTaken) == nil {          // never counted before?
            let alreadyInAlbum = PhotoStore.loadAll().count              // photos taken before this feature existed
            defaults.set(alreadyInAlbum, forKey: Key.memoriesTaken)      // start counting from there
            return alreadyInAlbum
        } else {
            return defaults.integer(forKey: Key.memoriesTaken)           // the saved count
        }
    }

    // PhotoStore calls this after every saved photo (from any thread)
    static func addMemory() {
        DispatchQueue.main.async {                                       // count on the main thread, one photo at a time
            let defaults = UserDefaults.standard
            if defaults.object(forKey: Key.memoriesTaken) == nil {       // never counted before?
                let inAlbum = PhotoStore.loadAll().count                 // the album already includes the new photo
                defaults.set(inAlbum, forKey: Key.memoriesTaken)         // start counting from there
            } else {
                let count = defaults.integer(forKey: Key.memoriesTaken)  // the saved count
                defaults.set(count + 1, forKey: Key.memoriesTaken)       // one more memory
            }
        }
    }

    // ── Walking (km) ────────────────────────────────────────

    // Ask the iPhone how far the player walked since the last count, and add it to the total
    private func countNewWalking() {
        if isCountingWalk {                                         // still asking from last time?
            return                                                  // → don't add the same walk twice
        }
        if CMPedometer.isDistanceAvailable() == false {             // this device can't measure distance (e.g. Simulator)
            return
        }

        let now = Date.now                                          // count up to this moment
        let secondsKept = BondTuning.walkHistoryDays * 24 * 60 * 60 // 7 days in seconds
        let oldestKept = now.addingTimeInterval(-secondsKept)       // the oldest moment the iPhone still has

        var from = Calendar.current.startOfDay(for: now)            // the very first time: count from the start of today
        let savedDate = UserDefaults.standard.object(forKey: Key.walkCountedUntil)  // counted before?
        if let countedUntil = savedDate as? Date {                  // yes
            from = countedUntil                                     // → continue where the last count stopped
        }
        if from < oldestKept {                                      // older than what the iPhone keeps?
            from = oldestKept                                       // → only ask for what still exists
        }
        if from >= now {                                            // nothing new to ask for
            return
        }

        isCountingWalk = true                                       // asking now
        // The first time, iOS asks "Allow Motion & Fitness?". The answer arrives later, on a background thread.
        pedometer.queryPedometerData(from: from, to: now) { [weak self] data, error in
            DispatchQueue.main.async {                              // change values on the main thread
                guard let self else {                               // the cat panel was closed meanwhile
                    return                                          // → nothing saved; it's counted next time
                }
                self.isCountingWalk = false                         // finished asking
                if let error {                                      // e.g. Motion & Fitness not allowed
                    print("⚠️ Couldn't read walking distance: \(error.localizedDescription)")
                    return
                }
                var meters: Double = 0                              // distance walked in this period
                if let distance = data?.distance {                  // did the iPhone measure a distance?
                    meters = distance.doubleValue                   // NSNumber → Double
                }
                let defaults = UserDefaults.standard
                let total = defaults.double(forKey: Key.walkedMeters) + meters  // add it to the saved total
                defaults.set(total, forKey: Key.walkedMeters)       // save the new total
                defaults.set(now, forKey: Key.walkCountedUntil)     // counted up to now
                self.walkedKm = total / 1000                        // metres → km (the bar updates by itself)
            }
        }
    }
}
