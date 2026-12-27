import Foundation
import Observation
import PaydayCore

@Observable @MainActor
final class PaydayStore {
    private let defaults: UserDefaults
    let updates: UpdateStore
    let holidays: HolidayStore
    private(set) var snapshot: PaySnapshot?
    private(set) var hidden: Bool
    var showFloatingWhenHidden: Bool {
        didSet { defaults.set(showFloatingWhenHidden, forKey: "showFloatingWhenHidden") }
    }
    var buddy: Buddy {
        didSet {
            guard buddy != oldValue else { return }
            defaults.set(buddy.rawValue, forKey: "buddy")
            onChange?()
        }
    }
    var celebrateAtEnd: Bool {
        didSet { defaults.set(!celebrateAtEnd, forKey: "skipClockOut") }
    }
    @ObservationIgnored var onClockOut: (() -> Void)?
    @ObservationIgnored var onChange: (() -> Void)?

    init(defaults: UserDefaults = .standard, holidayClient: HolidayClient = .live,
         updateClient: UpdateClient = .live, updateInstaller: UpdateInstaller = .live, now: Date = .now) {
        self.defaults = defaults
        updates = UpdateStore(defaults: defaults, client: updateClient, installer: updateInstaller)
        holidays = HolidayStore(defaults: defaults, client: holidayClient, now: now)
        celebrateAtEnd = !defaults.bool(forKey: "skipClockOut")
        buddy = Buddy(rawValue: defaults.string(forKey: "buddy") ?? "") ?? .corgi
        hidden = defaults.bool(forKey: "hideAmounts")
        showFloatingWhenHidden = defaults.bool(forKey: "showFloatingWhenHidden")
        if let data = defaults.data(forKey: "payPlan"),
           var plan = try? JSONDecoder().decode(PayPlan.self, from: data),
           plan.validationError == nil {
            // Legacy plans stored the suggested value even when the user never chose fixed days.
            // Leave the original data untouched until the next save.
            if !defaults.bool(forKey: "fixedDaysSelected"), plan.fixedDays == plan.suggestedDays {
                plan.fixedDays = nil
            }
            snapshot = PaySnapshot(plan: plan, now: now, holidays: holidays.calendar)
        }
    }

    func update(now: Date = .now) {
        guard let previous = snapshot else { return }
        let next = PaySnapshot(plan: previous.plan, now: now, holidays: holidays.calendar)
        snapshot = next
        onChange?()
        // Saving a schedule, reopening after work or waking up hours later must not trigger a party.
        guard celebrateAtEnd, next.phase == .finished, previous.dayKey == next.dayKey,
              previous.phase == .working || previous.phase == .lunch,
              previous.countdown <= 60, defaults.integer(forKey: "celebratedDay") != next.dayKey else { return }
        let c = Calendar(identifier: .gregorian).dateComponents([.hour, .minute], from: now)
        guard c.hour! * 60 + c.minute! == next.plan.end else { return }
        defaults.set(next.dayKey, forKey: "celebratedDay")
        onClockOut?()
    }

    func save(_ plan: PayPlan) {
        guard plan.validationError == nil, let data = try? JSONEncoder().encode(plan) else { return }
        defaults.set(data, forKey: "payPlan")
        defaults.set(plan.fixedDays != nil, forKey: "fixedDaysSelected")
        snapshot = PaySnapshot(plan: plan, now: .now, holidays: holidays.calendar)
        onChange?()
    }

    func togglePrivacy() {
        hidden.toggle()
        defaults.set(hidden, forKey: "hideAmounts")
        onChange?()
    }

    func toggleToday() {
        guard let snapshot else { return }
        var plan = snapshot.plan
        let key = snapshot.dayKey
        if plan.exceptions[key] == nil {
            plan.exceptions[key] = !snapshot.isWorkday
        } else {
            plan.exceptions.removeValue(forKey: key)
        }
        save(plan)
    }
}
