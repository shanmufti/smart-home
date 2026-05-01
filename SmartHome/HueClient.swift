//
//  HueClient.swift
//  SmartHome
//
//  Created by Shan Mufti on 2026-02-06.
//

import Foundation

struct HueConfig: Decodable {
    let name: String
    let mac: String
    let swversion: String
}

struct HueScene: Decodable {
    let name: String
    let group: String?
    let type: String?
}

struct HueGroup: Decodable {
    struct State: Decodable {
        var anyOn: Bool?
        var allOn: Bool?

        private enum CodingKeys: String, CodingKey {
            case anyOn = "any_on"
            case allOn = "all_on"
        }
    }

    struct Action: Decodable {
        var on: Bool?
    }

    let name: String
    let type: String?
    let lights: [String]?
    var state: State?
    var action: Action?
}

struct HueClient {
    let bridgeIP: String
    let username: String

    private let session: URLSession = {
        let cfg = URLSessionConfiguration.ephemeral
        cfg.timeoutIntervalForRequest = 2.0
        cfg.timeoutIntervalForResource = 2.0
        return URLSession(configuration: cfg)
    }()

    private func url(path: String) throws -> URL {
        guard !bridgeIP.isEmpty else {
            throw NSError(domain: "HueClient", code: 0, userInfo: [
                NSLocalizedDescriptionKey: "Bridge IP is empty."
            ])
        }
        return URL(string: "http://\(bridgeIP)\(path)")!
    }

    private func request<T: Decodable>(_ path: String) async throws -> T {
        guard !username.isEmpty else {
            throw NSError(domain: "HueClient", code: 0, userInfo: [
                NSLocalizedDescriptionKey: "Username (API key) is empty."
            ])
        }
        let endpoint = try url(path: "/api/\(username)\(path)")
        let (data, resp) = try await session.data(from: endpoint)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw NSError(domain: "HueClient", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "Hue bridge returned a non-200 response."
            ])
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    func getConfig() async throws -> HueConfig {
        try await request("/config")
    }

    func getGroups() async throws -> [String: HueGroup] {
        try await request("/groups")
    }

    func getScenes() async throws -> [String: HueScene] {
        try await request("/scenes")
    }

    func putGroupAction(groupID: String, body: [String: Any]) async throws {
        let endpoint = try url(path: "/api/\(username)/groups/\(groupID)/action")
        var req = URLRequest(url: endpoint)
        req.httpMethod = "PUT"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])

        let (_, resp) = try await session.data(for: req)
        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw NSError(domain: "HueClient", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "Hue bridge returned a non-200 response."
            ])
        }
    }

    func recallScene(groupID: String, sceneID: String) async throws {
        try await putGroupAction(groupID: groupID, body: ["scene": sceneID])
    }

    func setGroupPower(groupID: String, isOn: Bool) async throws {
        try await putGroupAction(groupID: groupID, body: ["on": isOn])
    }
}
