//
//  AuthManager.swift
//  BeWheel2
//
//  Created by Laura Opsahl-Ong on 8/18/25.
//


import AuthenticationServices
import CryptoKit
import FirebaseAuth
import FirebaseFirestore

final class AuthManager: NSObject, ObservableObject {
    @Published var user: User? = Auth.auth().currentUser
    private var currentNonce: String?

    override init() {
        super.init()
        Auth.auth().addStateDidChangeListener { _, user in
            self.user = user
            if let u = user { self.ensureUserDoc(u) }
        }
    }

    // MARK: - Public API
    func startSignInWithApple() {
        let req = ASAuthorizationAppleIDProvider().createRequest()
        let nonce = randomNonce()
        currentNonce = nonce
        req.requestedScopes = [.fullName, .email]
        req.nonce = sha256(nonce)
        let controller = ASAuthorizationController(authorizationRequests: [req])
        controller.delegate = self
        controller.presentationContextProvider = self
        controller.performRequests()
    }

    func signOut() throws { try Auth.auth().signOut() }

    // MARK: - Firestore profile
    private func ensureUserDoc(_ user: User) {
        let db = Firestore.firestore()
        let ref = db.collection("users").document(user.uid)
        ref.setData([
            "displayName": user.displayName ?? "",
            "email": user.email ?? "",
            "createdAt": FieldValue.serverTimestamp()
        ], merge: true)
    }

    // MARK: - Nonce helpers
    private func randomNonce(length: Int = 32) -> String {
        let charset = Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        var result = ""; var remaining = length
        while remaining > 0 {
            var random: UInt8 = 0; let err = SecRandomCopyBytes(kSecRandomDefault, 1, &random)
            if err == errSecSuccess { result.append(charset[Int(random) % charset.count]); remaining -= 1 }
        }
        return result
    }
    private func sha256(_ input: String) -> String {
        let hashed = SHA256.hash(data: Data(input.utf8))
        return hashed.compactMap { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - ASAuthorizationControllerDelegate
extension AuthManager: ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }.first ?? UIWindow()
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization auth: ASAuthorization) {
        guard let appleID = auth.credential as? ASAuthorizationAppleIDCredential,
              let idTokenData = appleID.identityToken,
              let idToken = String(data: idTokenData, encoding: .utf8),
              let rawNonce = currentNonce else { return }

        let credential = OAuthProvider.appleCredential(withIDToken: idToken, rawNonce: rawNonce, fullName: appleID.fullName)

        Task { @MainActor in
            do {
                _ = try await Auth.auth().signIn(with: credential)
                // Auth listener will create/merge Firestore user doc
            } catch {
                print("Apple sign-in → Firebase failed: \(error)")
            }
        }
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        print("Apple sign-in error: \(error)")
    }
}
