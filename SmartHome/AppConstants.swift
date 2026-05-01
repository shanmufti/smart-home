//
//  AppConstants.swift
//  SmartHome
//
//  Created by Shan Mufti on 2026-02-06.
//

import Foundation

struct AppConfiguration {
    struct Hue {
        let bridgeIP: String
        let username: String
        let defaultGroupID: String
        let storybookSceneID: String
        let daytimeSceneID: String
    }

    struct Sonos {
        let speakerIP: String
    }

    let hue: Hue
    let sonos: Sonos
    /// macOS Calendar app calendar title to read for Zoom-style events.
    let zoomCalendarName: String

    /// Loads `Secrets.plist` when present in the app bundle; otherwise `Secrets.example.plist`.
    static let `default` = AppConfiguration.loadFromPlist()
}

private extension AppConfiguration {
    static func loadFromPlist() -> AppConfiguration {
        let bundle = Bundle.main
        let urls: [URL] = [
            bundle.url(forResource: "Secrets", withExtension: "plist"),
            bundle.url(forResource: "Secrets.example", withExtension: "plist"),
        ].compactMap { $0 }

        guard let url = urls.first,
              let data = try? Data(contentsOf: url),
              let root = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        else {
            return .empty
        }

        func str(_ key: String) -> String {
            (root[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        }

        let calendarName = str("ZoomCalendarName")
        return AppConfiguration(
            hue: Hue(
                bridgeIP: str("HueBridgeIP"),
                username: str("HueUsername"),
                defaultGroupID: str("HueDefaultGroupID"),
                storybookSceneID: str("HueStorybookSceneID"),
                daytimeSceneID: str("HueDaytimeSceneID")
            ),
            sonos: Sonos(speakerIP: str("SonosSpeakerIP")),
            zoomCalendarName: calendarName.isEmpty ? "Work" : calendarName
        )
    }

    static var empty: AppConfiguration {
        AppConfiguration(
            hue: Hue(bridgeIP: "", username: "", defaultGroupID: "", storybookSceneID: "", daytimeSceneID: ""),
            sonos: Sonos(speakerIP: ""),
            zoomCalendarName: "Work"
        )
    }
}
