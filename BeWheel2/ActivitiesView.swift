import SwiftUI

struct ActivitiesView: View {
    @EnvironmentObject var store: ItemStore
    @State private var newItem = ""

    var body: some View {
        VStack {
            HStack {
                TextField("Enter Activity", text: $newItem)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(addItem)
                Button("Add", action: addItem)
                    .buttonStyle(.borderedProminent)
                    .disabled(newItem.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding()

            List {
                ForEach(store.items, id: \.self) { item in
                    Text(item)
                }
                .onDelete(perform: deleteItems)
                .onMove(perform: moveItems)
            }
        }
        .navigationTitle("Activity List")
        .toolbar { EditButton() }
    }

    // MARK: - Actions
    private func addItem() {
        let t = newItem.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        if !store.items.contains(where: { $0.caseInsensitiveCompare(t) == .orderedSame }) {
            store.items.append(t)
        }
        newItem = ""
    }

    private func deleteItems(at offsets: IndexSet) {
        store.items.remove(atOffsets: offsets)
    }

    private func moveItems(from source: IndexSet, to destination: Int) {
        store.items.move(fromOffsets: source, toOffset: destination)
    }
}

