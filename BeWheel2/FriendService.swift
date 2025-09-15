//
//  FriendService.swift
//  BeWheel2
//
//  Created by Laura Opsahl-Ong on 9/15/25.
//

// FriendService.swift
import Foundation
import FirebaseAuth
import FirebaseFirestore

final class FriendService {
    private let db = Firestore.firestore()

    struct FriendRequest: Identifiable, Codable {
        let id: String
        let fromUid: String
        let fromUsername: String
        let toUid: String
        let toUsername: String
        let status: String
        let createdAt: Timestamp?
        let updatedAt: Timestamp?
    }

    // MARK: - Send a request (by toUid or toUsername lookup)
    func sendFriendRequest(toUid: String,
                           toUsername: String,
                           completion: @escaping (Error?) -> Void) {
        guard let me = Auth.auth().currentUser else { return completion(FriendError.notLoggedIn) }
        // You likely store the current user's username locally or fetch from /users
        fetchMyProfile { result in
            switch result {
            case .failure(let err): completion(err)
            case .success(let myUsername):
                let doc = self.db.collection("friendRequests").document()
                let data: [String: Any] = [
                    "fromUid": me.uid,
                    "fromUsername": myUsername,
                    "toUid": toUid,
                    "toUsername": toUsername.lowercased(),
                    "status": "pending",
                    "createdAt": FieldValue.serverTimestamp(),
                    "updatedAt": FieldValue.serverTimestamp()
                ]
                doc.setData(data, completion: completion)
            }
        }
    }

    // MARK: - Accept / Decline / Cancel
    func accept(requestId: String, completion: @escaping (Error?) -> Void) {
        let ref = db.collection("friendRequests").document(requestId)
        db.runTransaction { txn, errorPointer in
            guard let snap = try? txn.getDocument(ref),
                  var req = snap.data(), (req["status"] as? String) == "pending"
            else { return nil }

            req["status"] = "accepted"
            req["updatedAt"] = FieldValue.serverTimestamp()
            txn.updateData(req, forDocument: ref)

            guard let fromUid = req["fromUid"] as? String,
                  let toUid = req["toUid"] as? String,
                  let fromUsername = req["fromUsername"] as? String,
                  let toUsername = req["toUsername"] as? String
            else { return nil }

            // Create mirrored friendship docs
            let a = self.db.collection("users").document(fromUid).collection("friends").document(toUid)
            let b = self.db.collection("users").document(toUid).collection("friends").document(fromUid)

            txn.setData(["since": FieldValue.serverTimestamp(),
                         "username": toUsername], forDocument: a)
            txn.setData(["since": FieldValue.serverTimestamp(),
                         "username": fromUsername], forDocument: b)

            return nil
        } completion: { _, err in
            completion(err)
        }
    }

    func decline(requestId: String, completion: @escaping (Error?) -> Void) {
        db.collection("friendRequests").document(requestId)
            .updateData(["status": "declined",
                         "updatedAt": FieldValue.serverTimestamp()],
                        completion: completion)
    }

    func cancel(requestId: String, completion: @escaping (Error?) -> Void) {
        db.collection("friendRequests").document(requestId)
            .updateData(["status": "canceled",
                         "updatedAt": FieldValue.serverTimestamp()],
                        completion: completion)
    }

    // MARK: - Queries
    func listenIncomingPending(for uid: String,
                               handler: @escaping ([FriendRequest]) -> Void) -> ListenerRegistration {
        db.collection("friendRequests")
            .whereField("toUid", isEqualTo: uid)
            .whereField("status", isEqualTo: "pending")
            .order(by: "createdAt", descending: true)
            .addSnapshotListener { snap, _ in
                let items = snap?.documents.compactMap { doc -> FriendRequest? in
                    try? doc.data(as: FriendRequest.self)
                } ?? []
                handler(items)
            }
    }

    func listenFriends(for uid: String,
                       handler: @escaping ([String]) -> Void) -> ListenerRegistration {
        db.collection("users").document(uid).collection("friends")
            .order(by: "since", descending: true)
            .addSnapshotListener { snap, _ in
                let ids = snap?.documents.map { $0.documentID } ?? []
                handler(ids)
            }
    }

    // MARK: - Helpers
    private func fetchMyProfile(completion: @escaping (Result<String, Error>) -> Void) {
        guard let uid = Auth.auth().currentUser?.uid else {
            return completion(.failure(FriendError.notLoggedIn))
        }
        db.collection("users").document(uid).getDocument { doc, err in
            if let err = err { return completion(.failure(err)) }
            let username = (doc?.get("username") as? String) ?? "user\(uid.prefix(6))"
            completion(.success(username.lowercased()))
        }
    }

    enum FriendError: LocalizedError { case notLoggedIn }
}
