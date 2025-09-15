import SwiftUI
import FirebaseAuth
import FirebaseFirestore

@MainActor
final class FriendRequestsVM: ObservableObject {
    @Published var requests: [FriendService.FriendRequest] = []
    private let svc = FriendService()
    private var listener: ListenerRegistration?

    func start() {
        guard let uid = Auth.auth().currentUser?.uid else { return }
        listener = svc.listenIncomingPending(for: uid) { [weak self] items in
            Task { @MainActor in self?.requests = items }
        }
    }

    func stop() { listener?.remove(); listener = nil }

    func accept(_ id: String) {
        svc.accept(requestId: id) { _ in }
    }

    func decline(_ id: String) {
        svc.decline(requestId: id) { _ in }
    }
}

struct FriendRequestsView: View {
    @StateObject private var vm = FriendRequestsVM()

    var body: some View {
        List {
            ForEach(vm.requests) { req in
                HStack {
                    VStack(alignment: .leading) {
                        Text(req.fromUsername).bold()
                        Text("wants to be friends").font(.caption)
                    }
                    Spacer()
                    Button("Accept") { vm.accept(req.id) }
                    Button("Decline") { vm.decline(req.id) }
                        .buttonStyle(.borderless)
                }
            }
        }
        .onAppear { vm.start() }
        .onDisappear { vm.stop() }
        .navigationTitle("Requests")
    }
}
