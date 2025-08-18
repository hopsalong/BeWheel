import SwiftUI

struct LandingView: View {
    @EnvironmentObject var store: ItemStore

    // Wheel state…
    @State private var wheelRotation: Double = 0
    @State private var selectedIndex: Int? = nil
    @State private var isSpinning = false

    // Reminder settings (persisted)
    @AppStorage("remindersEnabled")  private var remindersEnabled: Bool = true
    @AppStorage("remindStartHour")   private var remindStartHour: Int = 17
    @AppStorage("remindStartMinute") private var remindStartMinute: Int = 0
    @AppStorage("remindEndHour")     private var remindEndHour: Int = 21
    @AppStorage("remindEndMinute")   private var remindEndMinute: Int = 0

    @State private var showInvalidWindowAlert = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                // Wheel…
                WheelView(items: store.items,
                          rotation: wheelRotation,
                          highlightIndex: selectedIndex,
                          labelStyle: .horizontal)
                    .frame(height: 280)
                    .padding(.top)

                // Spin button + result…
                VStack(spacing: 10) {
                    Button(isSpinning ? "Spinning…" : "Spin Wheel 🎡") { spin() }
                        .buttonStyle(.borderedProminent)
                        .disabled(store.items.isEmpty || isSpinning)

                    if let idx = selectedIndex, store.items.indices.contains(idx) {
                        Text("Selected: \(store.items[idx])").font(.headline)
                    }
                }
                .padding(.horizontal)

                // --- Reminder controls ---
                VStack(alignment: .leading, spacing: 12) {
                    Toggle("Daily reminder (random time in window)", isOn: $remindersEnabled)
                        .onChange(of: remindersEnabled) { _, on in
                            Task {
                                if on {
                                    let ok = await NotificationManager.shared.requestAuthorizationIfNeeded()
                                    if ok { await rescheduleReminders() } else { remindersEnabled = false }
                                } else {
                                    NotificationManager.shared.cancelAllSpinReminders()
                                }
                            }
                        }

                    // Start / End time pickers
                    HStack {
                        TimePicker(title: "Start", hour: $remindStartHour, minute: $remindStartMinute)
                        TimePicker(title: "End",   hour: $remindEndHour,   minute: $remindEndMinute)
                    }
                    .onChange(of: remindStartHour) { _, _ in scheduleIfValid() }
                    .onChange(of: remindStartMinute) { _, _ in scheduleIfValid() }
                    .onChange(of: remindEndHour) { _, _ in scheduleIfValid() }
                    .onChange(of: remindEndMinute) { _, _ in scheduleIfValid() }

                    Text("We’ll choose a random time between Start and End each day (local time) and schedule the next 14 days.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.horizontal)

                Spacer()

                NavigationLink("Manage Activities") { ActivitiesView() }
                    .buttonStyle(.bordered)
                    .padding(.bottom)
            }
            .navigationTitle("Home")
            .alert("End time must be after Start time (same day).", isPresented: $showInvalidWindowAlert) { }
        }
    }

    // MARK: - Scheduling helpers

    private func scheduleIfValid() {
        guard remindersEnabled else { return }
        Task { await rescheduleReminders() }
    }

    private func rescheduleReminders() async {
        let start = remindStartHour * 60 + remindStartMinute
        let end   = remindEndHour   * 60 + remindEndMinute
        if end <= start {
            showInvalidWindowAlert = true
            return
        }
        await NotificationManager.shared.scheduleRandomDailyReminders(
            startMinute: start, endMinute: end, daysAhead: 14
        )
    }

    // MARK: - Spin (unchanged)
    private func spin() {
        guard !store.items.isEmpty else { return }
        isSpinning = true
        let count = store.items.count
        let anglePer = 360.0 / Double(count)
        let target = Int.random(in: 0..<count)
        selectedIndex = target
        let targetMid = -90.0 + (Double(target) + 0.5) * anglePer
        let spins = 5.0
        let finalRotation = spins * 360.0 - targetMid
        wheelRotation = 0
        withAnimation(.easeOut(duration: 2.6)) { wheelRotation = finalRotation }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) {
            isSpinning = false
            #if os(iOS)
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            #endif
        }
    }
}


// Simple hour:minute picker using DatePicker bound to @AppStorage ints.
fileprivate struct TimePicker: View {
    let title: String
    @Binding var hour: Int
    @Binding var minute: Int

    @State private var date: Date = .init()

    var body: some View {
        VStack(alignment: .leading) {
            Text(title).font(.subheadline).bold()
            DatePicker("", selection: Binding(
                get: {
                    var comps = DateComponents()
                    comps.hour = hour; comps.minute = minute
                    return Calendar.current.date(from: comps) ?? Date()
                },
                set: { newDate in
                    let comps = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                    hour = comps.hour ?? hour
                    minute = comps.minute ?? minute
                }
            ), displayedComponents: [.hourAndMinute])
            .labelsHidden()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
