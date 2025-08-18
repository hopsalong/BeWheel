//
//  ItemStore.swift
//  BeWheel2
//
//  Created by Laura Opsahl-Ong on 8/18/25.
//


import Foundation

final class ItemStore: ObservableObject {
    @Published var items: [String] = [] {
        didSet { save() }
    }
    private let key = "activities.v1"

    init() { load() }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key) else { return }
        if let decoded = try? JSONDecoder().decode([String].self, from: data) {
            items = decoded
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
