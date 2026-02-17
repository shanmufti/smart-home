//
//  ContentView.swift
//  smart_home
//
//  Created by Shan Mufti on 2026-02-06.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var vm = SmartHomeViewModel()
    @State private var showHueDetails = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Hue Interface Tester")
                    .font(.title2)
                    .bold()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Bridge IP: \(AppConstants.hueBridgeIP)")
                    Text("Username: \(AppConstants.hueUsername)")
                    HStack {
                        Text("Group ID")
                            .frame(width: 90, alignment: .leading)
                        TextField("Optional", text: $vm.groupID)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 120)
                    }
                }

                HStack(spacing: 12) {
                    Button("Test Connection") {
                        Task { await vm.testConnection() }
                    }
                    .disabled(vm.isBusy)

                    Button("Load Groups") {
                        Task { await vm.loadGroups() }
                    }
                    .disabled(vm.isBusy)

                    Button("Load Scenes") {
                        Task { await vm.loadScenes() }
                    }
                    .disabled(vm.isBusy)
                }

                if let bridgeInfo = vm.bridgeInfo {
                    Text("Bridge: \(bridgeInfo.name) • \(bridgeInfo.mac) • \(bridgeInfo.swversion)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Divider()

                Button(showHueDetails ? "Hide Hue Details" : "Show Hue Details") {
                    showHueDetails.toggle()
                }
                .disabled(vm.isBusy)

                if showHueDetails {
                    if !vm.groups.isEmpty {
                        Text("Groups")
                            .font(.headline)
                        ForEach(vm.groups, id: \.id) { item in
                            Text("\(item.id) — \(item.group.name)")
                                .font(.callout)
                        }
                    }

                    if !vm.groupedScenes.isEmpty {
                        Text("Scenes By Group")
                            .font(.headline)
                        ForEach(vm.groupedScenes, id: \.groupID) { group in
                            Text("\(group.groupName) (\(group.groupID))")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            ForEach(group.scenes, id: \.id) { item in
                                HStack {
                                    Text("\(item.id) — \(item.scene.name)")
                                        .font(.callout)
                                    Spacer()
                                    Button("Recall") {
                                        Task {
                                            await vm.recallScene(groupID: group.groupID,
                                                                sceneID: item.id,
                                                                sceneName: item.scene.name)
                                        }
                                    }
                                    .disabled(vm.isBusy)
                                }
                            }
                        }
                    }
                }

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Quick Actions")
                        .font(.headline)

                    HStack(spacing: 12) {
                        Button("Pause Music + Storybook") {
                            Task { await vm.quickPauseAndStorybook() }
                        }
                        .disabled(vm.isBusy)

                        Button("Play Music + Daytime") {
                            Task { await vm.quickPlayAndDaytime() }
                        }
                        .disabled(vm.isBusy)
                    }
                }

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Sonos (Local API)")
                        .font(.headline)

                    Text(vm.sonosStatus)
                        .font(.callout)
                        .foregroundStyle(.secondary)

                    if let nowPlaying = vm.sonosNowPlaying {
                        let title = nowPlaying.trackTitle ?? "Unknown track"
                        let artist = nowPlaying.artist ?? "Unknown artist"
                        Text("Now Playing: \(nowPlaying.isPlaying ? "true" : "false") • \(title) — \(artist)")
                            .font(.callout)
                    } else {
                        Text("Now Playing: unknown")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }

                    HStack(spacing: 12) {
                        Button("Check Sonos") {
                            Task { await vm.checkSonos() }
                        }
                        .disabled(vm.isBusy)

                        Button("Play") {
                            Task { await vm.playSonos() }
                        }
                        .disabled(vm.isBusy)

                        Button("Pause") {
                            Task { await vm.pauseSonos() }
                        }
                        .disabled(vm.isBusy)
                    }
                }

                Divider()

                VStack(alignment: .leading, spacing: 8) {
                    Text("Calendar (Alayacare)")
                        .font(.headline)

                    Text(vm.isInZoomMeeting ? "In Zoom meeting" : "Not in meeting")
                        .font(.callout)
                        .foregroundStyle(vm.isInZoomMeeting ? .red : .secondary)

                    if let title = vm.currentZoomTitle, vm.isInZoomMeeting {
                        Text("Current: \(title)")
                            .font(.callout)
                    } else if let nextTitle = vm.nextZoomTitle, let nextStart = vm.nextZoomStart {
                        Text("Next: \(nextTitle) at \(nextStart.formatted(date: .omitted, time: .shortened))")
                            .font(.callout)
                    } else {
                        Text("No upcoming Zoom meetings")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                    }

                    HStack(spacing: 12) {
                        Button("Check Calendar") {
                            Task { await vm.checkCalendar() }
                        }
                        .disabled(vm.isBusy)
                    }
                }

                if vm.isBusy {
                    ProgressView()
                        .padding(.top, 6)
                }

                Text(vm.statusText)
                    .font(.callout)

                if let lastError = vm.lastError {
                    Text(lastError)
                        .font(.callout)
                        .foregroundStyle(.red)
                        .textSelection(.enabled)
                }

                Spacer()
            }
            .padding(20)
        }
        .frame(minWidth: 700, minHeight: 380)
        .alert("Error", isPresented: $vm.showError, actions: {
            Button("OK", role: .cancel) {}
        }, message: {
            Text(vm.lastError ?? "Unknown error.")
        })
        .task {
            await vm.startup()
        }
    }
}

#Preview {
    ContentView()
}
