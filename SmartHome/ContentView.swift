//
//  ContentView.swift
//  SmartHome
//
//  Created by Shan Mufti on 2026-02-06.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var vm = SmartHomeViewModel()
    @State private var sceneSearch = ""

    var body: some View {
        TabView {
            dashboardTab
                .tabItem {
                    Label("Dashboard", systemImage: "house")
                }

            roomsTab
                .tabItem {
                    Label("Rooms", systemImage: "lightbulb")
                }

            scenesTab
                .tabItem {
                    Label("Scenes", systemImage: "lightbulb.max")
                }

            settingsTab
                .tabItem {
                    Label("Settings", systemImage: "gearshape")
                }
        }
        .frame(minWidth: 980, minHeight: 620)
        .alert("Error", isPresented: $vm.showError, actions: {
            Button("OK", role: .cancel) {}
        }, message: {
            Text(vm.lastError ?? "Unknown error.")
        })
        .task {
            await vm.startup()
        }
    }

    private var dashboardTab: some View {
        ZStack {
            appBackground

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    headerSection
                    statusBar

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 340), spacing: 16)], spacing: 16) {
                        Card {
                            quickActionsCard
                        }
                        Card {
                            sonosCard
                        }
                        Card {
                            calendarCard
                        }
                        Card {
                            lightingHealthCard
                        }
                        Card {
                            roomSummaryCard
                        }
                    }
                }
                .padding(20)
            }
        }
    }

    private var roomsTab: some View {
        ZStack {
            appBackground

            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Room Lighting")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                    Spacer()
                    Button {
                        Task { await vm.loadGroups() }
                    } label: {
                        Label("Refresh Rooms", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(vm.isBusy)
                }

                if vm.controllableRooms.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "lightbulb.slash")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        Text("No controllable rooms found")
                            .font(.headline)
                        Text("Refresh rooms to load the latest Hue groups.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(vm.controllableRooms, id: \.id) { room in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(room.group.name)
                                        .font(.headline)
                                    Text("Group \(room.id)")
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                }

                                Spacer()

                                roomStateBadge(for: room.group)

                                Button("On") {
                                    Task {
                                        await vm.setRoomPower(groupID: room.id, roomName: room.group.name, isOn: true)
                                    }
                                }
                                .buttonStyle(.borderedProminent)
                                .disabled(vm.isBusy)

                                Button("Off") {
                                    Task {
                                        await vm.setRoomPower(groupID: room.id, roomName: room.group.name, isOn: false)
                                    }
                                }
                                .buttonStyle(.bordered)
                                .disabled(vm.isBusy)
                            }
                            .padding(.vertical, 4)
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .background(Color.clear)
                }
            }
            .padding(20)
        }
    }

    private var scenesTab: some View {
        ZStack {
            appBackground

            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    Text("Scene Browser")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                    Spacer()
                    Button {
                        Task {
                            await vm.loadGroups()
                            await vm.loadScenes()
                        }
                    } label: {
                        Label("Refresh", systemImage: "arrow.clockwise")
                    }
                    .buttonStyle(.bordered)
                    .disabled(vm.isBusy)
                }

                HStack(spacing: 10) {
                    Picker("Room", selection: $vm.groupID) {
                        Text("All Rooms").tag("")
                        ForEach(vm.groups, id: \.id) { item in
                            Text(item.group.name).tag(item.id)
                        }
                    }
                    .pickerStyle(.menu)

                    TextField("Search scenes", text: $sceneSearch)
                        .textFieldStyle(.roundedBorder)
                }

                if filteredSceneGroups.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .font(.title2)
                            .foregroundStyle(.secondary)
                        Text("No scenes found")
                            .font(.headline)
                        Text("Try another room or search term.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(filteredSceneGroups, id: \.groupID) { group in
                            Section("\(group.groupName) (\(group.scenes.count))") {
                                ForEach(group.scenes, id: \.id) { item in
                                    HStack {
                                        Text(item.scene.name)
                                        Spacer()
                                        Button("Recall") {
                                            Task {
                                                await vm.recallScene(groupID: group.groupID,
                                                                     sceneID: item.id,
                                                                     sceneName: item.scene.name)
                                            }
                                        }
                                        .buttonStyle(.bordered)
                                        .disabled(vm.isBusy)
                                    }
                                }
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                    .background(Color.clear)
                }
            }
            .padding(20)
        }
    }

    private var settingsTab: some View {
        ZStack {
            appBackground

            VStack(alignment: .leading, spacing: 16) {
                Text("Settings")
                    .font(.system(size: 30, weight: .bold, design: .rounded))

                Card {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Connection & Diagnostics")
                            .font(.headline)
                        Text("Device addresses and keys are loaded from app configuration and hidden from this screen.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        HStack(spacing: 10) {
                            Button {
                                Task { await vm.testConnection() }
                            } label: {
                                Label("Test Hue Bridge", systemImage: "dot.radiowaves.left.and.right")
                            }
                            .buttonStyle(.bordered)
                            .disabled(vm.isBusy)

                            Button {
                                Task { await vm.refreshAll() }
                            } label: {
                                Label("Sync All Devices", systemImage: "arrow.triangle.2.circlepath")
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(vm.isBusy)
                        }
                    }
                }

                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Bridge")
                            .font(.headline)
                        if let bridgeInfo = vm.bridgeInfo {
                            Text("\(bridgeInfo.name) • \(bridgeInfo.mac) • \(bridgeInfo.swversion)")
                                .font(.subheadline)
                        } else {
                            Text("No bridge details loaded yet.")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Spacer()
            }
            .padding(20)
        }
    }

    private var headerSection: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Smart Home Dashboard")
                    .font(.system(size: 32, weight: .bold, design: .rounded))
                Text("Modern controls for lights, music, and meeting automation")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Label(vm.isBusy ? "Updating" : "Ready", systemImage: vm.isBusy ? "arrow.triangle.2.circlepath" : "checkmark.circle.fill")
                .font(.callout.weight(.semibold))
                .foregroundStyle(vm.isBusy ? .blue : .green)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.white.opacity(0.9), in: Capsule())
        }
    }

    private var statusBar: some View {
        HStack(spacing: 10) {
            Button {
                Task { await vm.refreshAll() }
            } label: {
                Label("Refresh All", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.borderedProminent)
            .disabled(vm.isBusy)

            Spacer()

            if let lastError = vm.lastError {
                Text(lastError)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .lineLimit(1)
            } else {
                Text(vm.statusText)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    private var quickActionsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Quick Actions")
                .font(.headline)
            Text("One-tap routines for daytime and meetings")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Button {
                Task { await vm.quickPauseAndStorybook() }
            } label: {
                Label("Meeting Mode", systemImage: "moon.stars.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(vm.isBusy)

            Button {
                Task { await vm.quickPlayAndDaytime() }
            } label: {
                Label("Daytime Mode", systemImage: "sun.max.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)
            .disabled(vm.isBusy)
        }
    }

    private var sonosCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Sonos")
                .font(.headline)
            Text(vm.sonosStatus)
                .font(.subheadline)
                .foregroundStyle(.secondary)

            if let nowPlaying = vm.sonosNowPlaying {
                let title = nowPlaying.trackTitle ?? "Unknown track"
                let artist = nowPlaying.artist ?? "Unknown artist"
                Text("\(nowPlaying.isPlaying ? "Playing" : "Paused"): \(title) — \(artist)")
                    .font(.subheadline)
            } else {
                Text("Now playing data is unavailable.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 8) {
                Button {
                    Task { await vm.checkSonos() }
                } label: {
                    Label("Refresh", systemImage: "waveform")
                }
                .buttonStyle(.bordered)
                .disabled(vm.isBusy)

                Button {
                    Task { await vm.playSonos() }
                } label: {
                    Label("Play", systemImage: "play.fill")
                }
                .buttonStyle(.borderedProminent)
                .disabled(vm.isBusy)

                Button {
                    Task { await vm.pauseSonos() }
                } label: {
                    Label("Pause", systemImage: "pause.fill")
                }
                .buttonStyle(.bordered)
                .disabled(vm.isBusy)
            }
        }
    }

    private var calendarCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Calendar")
                .font(.headline)
            Text(vm.isInZoomMeeting ? "In Zoom meeting" : "No active meeting")
                .font(.subheadline)
                .foregroundStyle(vm.isInZoomMeeting ? .red : .secondary)

            if let title = vm.currentZoomTitle, vm.isInZoomMeeting {
                Text("Current: \(title)")
                    .font(.subheadline)
            } else if let nextTitle = vm.nextZoomTitle, let nextStart = vm.nextZoomStart {
                Text("Next: \(nextTitle) at \(nextStart.formatted(date: .omitted, time: .shortened))")
                    .font(.subheadline)
            } else {
                Text("No upcoming Zoom meetings.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Button {
                Task { await vm.checkCalendar() }
            } label: {
                Label("Check Calendar", systemImage: "calendar")
            }
            .buttonStyle(.bordered)
            .disabled(vm.isBusy)
        }
    }

    private var lightingHealthCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Lighting")
                .font(.headline)
            if let bridgeInfo = vm.bridgeInfo {
                Text("Connected: \(bridgeInfo.name)")
                    .font(.subheadline)
            } else {
                Text("Bridge details are available after a connection test.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Button {
                Task {
                    await vm.loadGroups()
                    await vm.loadScenes()
                }
            } label: {
                Label("Refresh Rooms & Scenes", systemImage: "lightbulb.2")
            }
            .buttonStyle(.bordered)
            .disabled(vm.isBusy)

            Text("\(vm.groups.count) rooms • \(vm.scenes.count) scenes")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private var roomSummaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Room States")
                .font(.headline)

            let rooms = vm.controllableRooms
            let onCount = rooms.reduce(0) { partial, room in
                partial + ((vm.roomPowerState(for: room.group) ?? false) ? 1 : 0)
            }

            Text("\(onCount) on • \(rooms.count - onCount) off")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Button {
                Task { await vm.loadGroups() }
            } label: {
                Label("Refresh Room States", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.bordered)
            .disabled(vm.isBusy)
        }
    }

    private var filteredSceneGroups: [(groupID: String, groupName: String, scenes: [(id: String, scene: HueScene)])] {
        let textFilter = sceneSearch.trimmingCharacters(in: .whitespacesAndNewlines)

        return vm.groupedScenes.compactMap { group in
            if !vm.groupID.isEmpty && group.groupID != vm.groupID {
                return nil
            }

            let scenes = group.scenes.filter { item in
                textFilter.isEmpty || item.scene.name.localizedCaseInsensitiveContains(textFilter)
            }

            return scenes.isEmpty ? nil : (groupID: group.groupID, groupName: group.groupName, scenes: scenes)
        }
    }

    private var appBackground: some View {
        LinearGradient(colors: [Color(red: 0.95, green: 0.97, blue: 1.0), Color(red: 0.98, green: 0.99, blue: 0.96)],
                       startPoint: .topLeading,
                       endPoint: .bottomTrailing)
            .ignoresSafeArea()
    }

    @ViewBuilder
    private func roomStateBadge(for group: HueGroup) -> some View {
        let state = vm.roomPowerState(for: group)
        if let state {
            Label(state ? "On" : "Off", systemImage: state ? "lightbulb.fill" : "lightbulb")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(state ? .yellow : .secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.9), in: Capsule())
        } else {
            Label("Unknown", systemImage: "questionmark.circle")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.9), in: Capsule())
        }
    }
}

private struct Card<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            content
        }
        .padding(16)
        .background(Color.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.black.opacity(0.06), lineWidth: 1)
        }
    }
}

#Preview {
    ContentView()
}
