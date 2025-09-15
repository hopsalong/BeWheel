import SwiftUI
import FirebaseAuth
import FirebaseFirestore

@MainActor
final class AddFriendViewModel: ObservableObject {
    @Published var username: String = ""
    @Published var isSending: Bool = false
    @Published var errorText: String?

    private let db = Firestore.firestore()
    private let svc = FriendService()

    func send() async {
        guard let me = Auth.auth().currentUser else {
            errorText = "Not signed in"; return
        }
        isSending = true
        defer { isSending = false }

        do {
            // Lookup recipient by username
            let snap = try await db.collection("users")
                .whereField("username", isEqualTo: username.lowercased())
                .limit(to: 1)
                .getDocuments()

            guard let doc = snap.documents.first,
                  doc.documentID != me.uid else {
                errorText = "User not found (or that's you)"
                return
            }

            let toUid = doc.documentID
            let toUsername = (doc.get("username") as? String) ?? username.lowercased()

            // Bridge callback API
            await withCheckedContinuation { cont in
                svc.sendFriendRequest(toUid: toUid, toUsername: toUsername) { err in
                    if let err { self.errorText = err.localizedDescription }
                    cont.resume()
                }
            }
        } catch {
            errorText = error.localizedDescription
        }
    }
}

struct AddFriendView: View {
    @StateObject private var vm = AddFriendViewModel()

    var body: some View {
        VStack(spacing: 12) {
            TextField("@username", text: $vm.username)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .textFieldStyle(.roundedBorder)

            Button(vm.isSending ? "Sending..." : "Send Request") {
                Task { await vm.send() }
            }
            .disabled(vm.username.isEmpty || vm.isSending)

            if let e = vm.errorText {
                Text(e).foregroundStyle(.red).font(.footnote)
            }
            Spacer()
        }
        .padding()
        .navigationTitle("Add Friend")
    }
}
