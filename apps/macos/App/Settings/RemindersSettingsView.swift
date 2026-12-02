import OSWidgetKit
import SwiftUI

/// The "Nhắc nhở" tab of the settings window: the reminders defined on this Mac, each with an enable
/// switch, its schedule, an edit and a delete button, then the two thresholds shared by every reminder.
/// Every change is saved to `ReminderStore` at once; the runner picks it up from there.
struct RemindersSettingsView: View {
    let store: ReminderStore
    @State private var editing: ReminderDraft?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            list
            HStack {
                Button("Thêm nhắc nhở…") { editing = ReminderDraft() }
                Spacer()
            }
            Divider()
            ReminderThresholdsView(store: store)
        }
        .padding(20)
        .frame(width: 520)
        .sheet(item: $editing) { draft in
            ReminderEditorView(draft: draft, store: store) { editing = nil }
        }
    }

    @ViewBuilder
    private var list: some View {
        if store.reminders.isEmpty {
            Text("Chưa có nhắc nhở nào.")
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, minHeight: 120)
                .background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 8))
        } else {
            List {
                ForEach(store.reminders) { reminder in
                    ReminderRow(
                        reminder: reminder,
                        onToggle: { store.setEnabled(id: reminder.id, $0) },
                        onEdit: { editing = ReminderDraft(reminder) },
                        onDelete: { store.remove(id: reminder.id) }
                    )
                }
            }
            .listStyle(.bordered(alternatesRowBackgrounds: true))
            .frame(height: 220)
        }
    }
}

private struct ReminderRow: View {
    let reminder: Reminder
    let onToggle: (Bool) -> Void
    let onEdit: () -> Void
    let onDelete: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Toggle("Bật", isOn: Binding(get: { reminder.enabled }, set: { onToggle($0) }))
                .toggleStyle(.switch)
                .controlSize(.mini)
                .labelsHidden()
            VStack(alignment: .leading, spacing: 2) {
                Text(reminder.title)
                    .fontWeight(.medium)
                    .lineLimit(1)
                Text(reminder.schedule.summary)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .opacity(reminder.enabled ? 1 : 0.5)
            Spacer()
            Button("Sửa", systemImage: "pencil", action: onEdit)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Sửa")
            Button("Xoá", systemImage: "trash", action: onDelete)
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .help("Xoá")
        }
        .padding(.vertical, 3)
        .contentShape(Rectangle())
        .onTapGesture(count: 2, perform: onEdit)
    }
}

/// The break that resets the active-use count and the catch-up window for a missed time-of-day fire.
struct ReminderThresholdsView: View {
    let store: ReminderStore

    var body: some View {
        Form {
            minutesField(
                "Nghỉ bao lâu thì tính lại từ đầu",
                value: Binding(
                    get: { store.settings.breakMinutes },
                    set: { store.setSettings(ReminderSettings(breakMinutes: $0, catchUpMinutes: store.settings.catchUpMinutes)) }
                ),
                range: ReminderSettings.breakMinutesRange
            )
            minutesField(
                "Nhắc bù khi máy thức nếu trễ không quá",
                value: Binding(
                    get: { store.settings.catchUpMinutes },
                    set: { store.setSettings(ReminderSettings(breakMinutes: store.settings.breakMinutes, catchUpMinutes: $0)) }
                ),
                range: ReminderSettings.catchUpMinutesRange,
                note: "0 = không nhắc bù"
            )
        }
    }

    private func minutesField(_ label: String, value: Binding<Int>, range: ClosedRange<Int>, note: String? = nil) -> some View {
        LabeledContent(label) {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    TextField(label, value: value, format: .number)
                        .labelsHidden()
                        .textFieldStyle(.roundedBorder)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 52)
                    Stepper(label, value: value, in: range)
                        .labelsHidden()
                    Text("phút")
                }
                if let note {
                    Text(note)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

/// What the add/edit sheet starts from: a new reminder, or a copy of a stored one.
struct ReminderDraft: Identifiable {
    enum Kind: Hashable {
        case activeUse
        case daily
    }

    let id: UUID
    let isNew: Bool
    var enabled = true
    var title = ""
    var text = ""
    var kind = Kind.activeUse
    var minutes = 20
    var hour = 9
    var minute = 0
    var weekdays: Set<Int> = [2, 3, 4, 5, 6]

    init() {
        id = UUID()
        isNew = true
    }

    init(_ reminder: Reminder) {
        id = reminder.id
        isNew = false
        enabled = reminder.enabled
        title = reminder.title
        text = reminder.text
        switch reminder.schedule {
        case .activeUse(let minutes):
            kind = .activeUse
            self.minutes = minutes
        case .daily(let hour, let minute, let weekdays):
            kind = .daily
            self.hour = hour
            self.minute = minute
            self.weekdays = weekdays
        }
    }

    var schedule: Schedule {
        switch kind {
        case .activeUse: .activeUse(minutes: minutes)
        case .daily: .daily(hour: hour, minute: minute, weekdays: weekdays)
        }
    }
}

/// The add/edit sheet. Saving checks the reminder with `Reminder.validated` and shows the first problem
/// instead of closing.
struct ReminderEditorView: View {
    let store: ReminderStore
    let onClose: () -> Void
    @State private var draft: ReminderDraft
    @State private var message: String?

    init(draft: ReminderDraft, store: ReminderStore, message: String? = nil, onClose: @escaping () -> Void) {
        self.store = store
        self.onClose = onClose
        _draft = State(initialValue: draft)
        _message = State(initialValue: message)
    }

    var body: some View {
        Form {
            TextField("Tiêu đề", text: $draft.title, prompt: Text("Nhìn xa 6 m"))
            LabeledContent("Nội dung") {
                TextEditor(text: $draft.text)
                    .font(.body)
                    .scrollContentBackground(.hidden)
                    .padding(4)
                    .background(.background, in: RoundedRectangle(cornerRadius: 5))
                    .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(.separator))
                    .frame(height: 72)
            }
            Picker("Lịch", selection: $draft.kind) {
                Text("Theo thời gian dùng máy").tag(ReminderDraft.Kind.activeUse)
                Text("Theo giờ trong ngày").tag(ReminderDraft.Kind.daily)
            }
            .pickerStyle(.radioGroup)
            switch draft.kind {
            case .activeUse:
                LabeledContent("Nhắc sau mỗi") {
                    HStack(spacing: 6) {
                        TextField("Số phút", value: $draft.minutes, format: .number)
                            .labelsHidden()
                            .textFieldStyle(.roundedBorder)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 52)
                        Stepper("Số phút", value: $draft.minutes, in: Schedule.activeUseMinutes)
                            .labelsHidden()
                        Text("phút dùng máy")
                    }
                }
            case .daily:
                DatePicker("Giờ", selection: time, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.stepperField)
                LabeledContent("Ngày") {
                    HStack(spacing: 4) {
                        ForEach(Schedule.displayWeekdays, id: \.self) { weekday in
                            Toggle(Schedule.weekdayLabel(weekday), isOn: weekdayBinding(weekday))
                                .toggleStyle(WeekdayToggleStyle())
                        }
                    }
                }
            }
            if let message {
                Text(message)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button("Huỷ", role: .cancel, action: onClose)
                    .keyboardShortcut(.cancelAction)
                Button(draft.isNew ? "Thêm" : "Lưu", action: save)
                    .keyboardShortcut(.defaultAction)
            }
        }
        .textFieldStyle(.roundedBorder)
        .padding(20)
        .frame(width: 440)
    }

    /// The draft's hour and minute as a date today, for the time picker.
    private var time: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(bySettingHour: draft.hour, minute: draft.minute, second: 0, of: Date()) ?? Date()
            },
            set: { date in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
                draft.hour = parts.hour ?? draft.hour
                draft.minute = parts.minute ?? draft.minute
            }
        )
    }

    private func weekdayBinding(_ weekday: Int) -> Binding<Bool> {
        Binding(
            get: { draft.weekdays.contains(weekday) },
            set: { on in
                if on { draft.weekdays.insert(weekday) } else { draft.weekdays.remove(weekday) }
            }
        )
    }

    private func save() {
        let reminder = Reminder(id: draft.id, title: draft.title, text: draft.text, enabled: draft.enabled, schedule: draft.schedule)
        do {
            if draft.isNew {
                try store.add(reminder)
            } else {
                try store.update(reminder)
            }
            onClose()
        } catch {
            message = error.message
        }
    }
}

/// A weekday chip of the reminder sheet. A chosen day is filled with the accent colour and its label is
/// white and semibold; the others are a light grey chip. The system button style draws a chosen day in
/// grey when the window is not key, almost like the others, so this style does not follow the key state.
struct WeekdayToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 6, style: .continuous)
        Button {
            configuration.isOn.toggle()
        } label: {
            configuration.label
                .font(.system(size: 13, weight: configuration.isOn ? .semibold : .regular))
                .foregroundStyle(configuration.isOn ? AnyShapeStyle(Color.white) : AnyShapeStyle(.primary))
                .frame(minWidth: 36, minHeight: 22)
                .background(configuration.isOn ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.quaternary), in: shape)
                .overlay(shape.strokeBorder(configuration.isOn ? Color.clear : Color.secondary.opacity(0.4)))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
    }
}
