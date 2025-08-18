//
//  RootView.swift
//  BeWheel2
//
//  Created by Laura Opsahl-Ong on 8/18/25.
//


import SwiftUI
import FirebaseAuth

struct RootView: View {
    @StateObject private var auth = AuthManager()
    var body: some View {
        Group {
            if auth.user != nil { HomeView().environmentObject(auth) }
            else { SignInView().environmentObject(auth) }
        }
    }
}

struct SignInView: View {
    @EnvironmentObject var auth: AuthManager
    var body: some View {
        VStack(spacing: 16) {
            Text("Welcome").font(.largeTitle)
            Button("Sign in with Apple") { auth.startSignInWithApple() }
                .buttonStyle(.borderedProminent)
        }.padding()
    }
}

struct HomeView: View {
    @EnvironmentObject var auth: AuthManager
    var body: some View {
        VStack {
            Text("Signed in as \(auth.user?.uid ?? "")")
            Button("Sign out") { try? auth.signOut() }
        }
    }
}
