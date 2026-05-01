//
//  SmartHomeViewModel.swift
//  SmartHome
//
//  Created by Shan Mufti on 2026-02-06.
//

import Foundation
import Combine

@MainActor
final class SmartHomeViewModel: ObservableObject {
    @Published var groupID: String

    @Published var isBusy = false
    @Published var statusText = "Ready."
    @Published var lastError: String?
    @Published var showError = false

    @Published var bridgeInfo: HueConfig?
    @Published var groups: [(id: String, group: HueGroup)] = []
    @Published var scenes: [(id: String, scene: HueScene)] = []

    @Published var sonosNowPlaying: SonosNowPlaying?
    @Published var sonosStatus: String = "Sonos: Unknown"

    private let configuration: AppConfiguration
    private let hue: HueClient
    private let sonos: SonosAPI
    private let calendarService = CalendarService()
    private var zoomCalendarName: String { configuration.zoomCalendarName }

    @Published var isInZoomMeeting = false
    @Published var currentZoomTitle: String?
    @Published var nextZoomTitle: String?
    @Published var nextZoomStart: Date?
    @Published var nextZoomID: String?

    init() {
        self.configuration = .default
        self.hue = HueClient(bridgeIP: configuration.hue.bridgeIP, username: configuration.hue.username)
        self.sonos = SonosAPI(speakerIP: configuration.sonos.speakerIP)
        self.groupID = ""
    }

    init(configuration: AppConfiguration) {
        self.configuration = configuration
        self.hue = HueClient(bridgeIP: configuration.hue.bridgeIP, username: configuration.hue.username)
        self.sonos = SonosAPI(speakerIP: configuration.sonos.speakerIP)
        self.groupID = ""
    }

    var groupedScenes: [(groupID: String, groupName: String, scenes: [(id: String, scene: HueScene)])] {
        let groupNames = Dictionary(uniqueKeysWithValues: groups.map { ($0.id, $0.group.name) })
        let withGroup = scenes.compactMap { item -> (String, HueScene, String)? in
            guard let gid = item.scene.group else { return nil }
            return (gid, item.scene, item.id)
        }
        let grouped = Dictionary(grouping: withGroup, by: { $0.0 })
        let mapped: [(String, String, [(id: String, scene: HueScene)])] = grouped.map { key, values in
            let name = groupNames[key] ?? "Group \(key)"
            let items = values.map { (id: $0.2, scene: $0.1) }
                .sorted {
                    if $0.scene.name.caseInsensitiveCompare($1.scene.name) == .orderedSame {
                        return $0.id < $1.id
                    }
                    return $0.scene.name.localizedCaseInsensitiveCompare($1.scene.name) == .orderedAscending
                }
            return (key, name, items)
        }
        return mapped.sorted {
            if $0.1.caseInsensitiveCompare($1.1) == .orderedSame {
                return $0.0 < $1.0
            }
            return $0.1.localizedCaseInsensitiveCompare($1.1) == .orderedAscending
        }
    }

    var controllableRooms: [(id: String, group: HueGroup)] {
        groups.filter { !($0.group.lights?.isEmpty ?? true) }
    }

    private var isCalendarCheckRunning = false
    private var calendarTimer: Timer?
    private var lastTriggeredEventID: String?

    func startup() async {
        await run {
            let loaded = try await self.loadScenesAndGroups()
            self.scenes = loaded.scenes
            self.groups = loaded.groups
            self.statusText = "Loaded \(loaded.scenes.count) scenes"
        }
        Task { await self.checkCalendar() }
        startCalendarMonitor()
    }

    func refreshAll() async {
        await run {
            async let groupData = self.hue.getGroups()
            async let sceneData = self.hue.getScenes()
            async let nowPlaying = self.sonos.isPlaying()
            async let calendarStatus = self.calendarService.fetchZoomStatus(calendarName: self.zoomCalendarName)

            let groups = try await groupData
            let scenes = try await sceneData
            let sonosStatus = try await nowPlaying
            let calendar = try await calendarStatus

            self.groups = self.sortedGroups(from: groups)
            self.scenes = self.sortedScenes(from: scenes)
            self.sonosNowPlaying = sonosStatus
            self.sonosStatus = "Sonos: OK"
            self.isInZoomMeeting = calendar.isInMeeting
            self.currentZoomTitle = calendar.currentEventTitle
            self.nextZoomTitle = calendar.nextMeetingTitle
            self.nextZoomStart = calendar.nextMeetingStart
            self.nextZoomID = calendar.nextMeetingID

            try await self.triggerOneMinuteBeforeMeetingIfNeeded(status: calendar)
            self.statusText = "Updated lights, music, and calendar"
        }
    }

    func testConnection() async {
        await run {
            self.bridgeInfo = try await self.hue.getConfig()
            self.statusText = "Connected to \(self.bridgeInfo?.name ?? "Hue Bridge")"
        }
    }

    func loadGroups() async {
        await run {
            let data = try await self.hue.getGroups()
            self.groups = self.sortedGroups(from: data)
            self.statusText = "Loaded \(self.groups.count) groups"
        }
    }

    func loadScenes() async {
        await run {
            let data = try await self.hue.getScenes()
            self.scenes = self.sortedScenes(from: data)
            self.statusText = "Loaded \(self.scenes.count) scenes"
        }
    }

    func recallScene(groupID: String, sceneID: String, sceneName: String? = nil) async {
        await run {
            try await self.hue.recallScene(groupID: groupID, sceneID: sceneID)
            self.statusText = "Recalled scene: \(sceneName ?? sceneID)"
        }
    }

    func setRoomPower(groupID: String, roomName: String, isOn: Bool) async {
        await run {
            self.applyRoomPowerStateLocally(groupID: groupID, isOn: isOn)
            try await self.hue.setGroupPower(groupID: groupID, isOn: isOn)
            try await Task.sleep(nanoseconds: 350_000_000)
            let groups = try await self.hue.getGroups()
            self.groups = self.sortedGroups(from: groups)
            self.statusText = "\(roomName): \(isOn ? "On" : "Off")"
        }
    }

    func quickPauseAndStorybook() async {
        await run {
            try await self.setSceneAndMusicWithGroup(sceneID: self.configuration.hue.storybookSceneID,
                                                     groupID: self.configuration.hue.defaultGroupID,
                                                     playMusic: false)
        }
    }

    func quickPlayAndDaytime() async {
        await run {
            try await self.setSceneAndMusicWithGroup(sceneID: self.configuration.hue.daytimeSceneID,
                                                     groupID: self.configuration.hue.defaultGroupID,
                                                     playMusic: true)
        }
    }

    func checkSonos() async {
        await run {
            let result = try await self.sonos.isPlaying()
            self.sonosNowPlaying = result
            self.sonosStatus = "Sonos: OK"
            self.statusText = "Sonos: \(result.isPlaying ? "playing" : "not playing")"
        }
    }

    func playSonos() async {
        await run {
            try await self.sonos.play()
            let result = try await self.sonos.isPlaying()
            self.sonosNowPlaying = result
            self.sonosStatus = "Sonos: OK"
            self.statusText = "Sonos: playing"
        }
    }

    func pauseSonos() async {
        await run {
            try await self.sonos.pause()
            let result = try await self.sonos.isPlaying()
            self.sonosNowPlaying = result
            self.sonosStatus = "Sonos: OK"
            self.statusText = "Sonos: paused"
        }
    }

    func checkCalendar() async {
        if isCalendarCheckRunning { return }
        isCalendarCheckRunning = true
        defer { isCalendarCheckRunning = false }
        await run {
            let status = try await self.calendarService.fetchZoomStatus(calendarName: self.zoomCalendarName)
            self.isInZoomMeeting = status.isInMeeting
            self.currentZoomTitle = status.currentEventTitle
            self.nextZoomTitle = status.nextMeetingTitle
            self.nextZoomStart = status.nextMeetingStart
            self.nextZoomID = status.nextMeetingID
            if status.isInMeeting {
                self.statusText = "Calendar: In Zoom meeting"
            } else if let nextTitle = status.nextMeetingTitle, let nextStart = status.nextMeetingStart {
                let formatter = DateFormatter()
                formatter.timeStyle = .short
                formatter.dateStyle = .none
                self.statusText = "Next Zoom: \(nextTitle) at \(formatter.string(from: nextStart))"
            } else {
                self.statusText = "Calendar: No Zoom meetings"
            }

            try await self.triggerOneMinuteBeforeMeetingIfNeeded(status: status)
        }
    }

    private func startCalendarMonitor() {
        calendarTimer?.invalidate()
        calendarTimer = Timer.scheduledTimer(withTimeInterval: 30, repeats: true) { [weak self] _ in
            guard let self else { return }
            Task { await self.checkCalendar() }
        }
    }

    private func triggerOneMinuteBeforeMeetingIfNeeded(status: CalendarZoomStatus) async throws {
        guard let start = status.nextMeetingStart, let eventID = status.nextMeetingID else { return }
        let secondsUntil = start.timeIntervalSinceNow
        guard secondsUntil > 0 && secondsUntil <= 60 else { return }
        guard lastTriggeredEventID != eventID else { return }

        lastTriggeredEventID = eventID
        try await self.setSceneAndMusicWithGroup(sceneID: configuration.hue.storybookSceneID,
                                                 groupID: configuration.hue.defaultGroupID,
                                                 playMusic: false)
    }

    private func setSceneAndMusicWithGroup(sceneID: String, groupID: String, playMusic: Bool) async throws {
        do {
            try await self.hue.recallScene(groupID: groupID, sceneID: sceneID)
        } catch {
            try await Task.sleep(nanoseconds: 200_000_000)
            try await self.hue.recallScene(groupID: groupID, sceneID: sceneID)
        }

        do {
            if playMusic {
                try await self.sonos.play()
            } else {
                try await self.sonos.pause()
            }
        } catch {
            self.statusText = "Scene set, but Sonos failed: \(error.localizedDescription)"
            return
        }

        self.statusText = "Set scene \(sceneID) in group \(groupID) and \(playMusic ? "played" : "paused") music"
    }

    private func loadScenesAndGroups() async throws -> (scenes: [(id: String, scene: HueScene)], groups: [(id: String, group: HueGroup)]) {
        let sceneData = try await hue.getScenes()
        let groupData = try await hue.getGroups()
        let loadedScenes = sortedScenes(from: sceneData)
        let loadedGroups = sortedGroups(from: groupData)
        return (loadedScenes, loadedGroups)
    }

    private func sortedScenes(from scenes: [String: HueScene]) -> [(id: String, scene: HueScene)] {
        scenes.map { (id: $0.key, scene: $0.value) }
            .sorted {
                if $0.scene.name.caseInsensitiveCompare($1.scene.name) == .orderedSame {
                    return $0.id < $1.id
                }
                return $0.scene.name.localizedCaseInsensitiveCompare($1.scene.name) == .orderedAscending
            }
    }

    private func sortedGroups(from groups: [String: HueGroup]) -> [(id: String, group: HueGroup)] {
        groups.map { (id: $0.key, group: $0.value) }
            .sorted {
                if $0.group.name.caseInsensitiveCompare($1.group.name) == .orderedSame {
                    return $0.id < $1.id
                }
                return $0.group.name.localizedCaseInsensitiveCompare($1.group.name) == .orderedAscending
            }
    }

    private func applyRoomPowerStateLocally(groupID: String, isOn: Bool) {
        guard let idx = groups.firstIndex(where: { $0.id == groupID }) else { return }
        var group = groups[idx].group

        if group.action == nil {
            group.action = HueGroup.Action(on: isOn)
        } else {
            group.action?.on = isOn
        }

        if group.state == nil {
            group.state = HueGroup.State(anyOn: isOn, allOn: isOn)
        } else {
            group.state?.anyOn = isOn
            group.state?.allOn = isOn
        }

        groups[idx] = (id: groups[idx].id, group: group)
    }

    func roomPowerState(for group: HueGroup) -> Bool? {
        if let on = group.action?.on { return on }
        if let anyOn = group.state?.anyOn { return anyOn }
        if let allOn = group.state?.allOn { return allOn }
        return nil
    }

    private func run(_ work: @escaping () async throws -> Void) async {
        isBusy = true
        lastError = nil
        do {
            try await work()
        } catch {
            lastError = "Error: \(error.localizedDescription)"
            statusText = "Failed."
            showError = true
        }
        isBusy = false
    }
}
