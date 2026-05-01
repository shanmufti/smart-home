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

    static let `default` = AppConfiguration(
        hue: Hue(
            bridgeIP: "192.168.0.31",
            username: "VJUTzzkp4lkm2h7Ke5vzRNYTiX2DNjONEf1Hy-71",
            defaultGroupID: "83",
            storybookSceneID: "jr3NiyziyAAU5j7W",
            daytimeSceneID: "FhhQD3Z5amly6wtv"
        ),
        sonos: Sonos(speakerIP: "192.168.0.27")
    )
}
