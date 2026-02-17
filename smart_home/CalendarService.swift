//
//  CalendarService.swift
//  smart_home
//
//  Created by Shan Mufti on 2026-02-06.
//

import Foundation
import EventKit

struct CalendarZoomStatus {
    let isInMeeting: Bool
    let currentEventTitle: String?
    let currentEventID: String?
    let nextMeetingStart: Date?
    let nextMeetingTitle: String?
    let nextMeetingID: String?
}

final class CalendarService {
    private let store = EKEventStore()

    func fetchZoomStatus(calendarName: String, now: Date = Date()) async throws -> CalendarZoomStatus {
        try await requestAccessIfNeeded()

        let calendars = store.calendars(for: .event).filter { $0.title == calendarName }
        guard !calendars.isEmpty else {
            throw NSError(domain: "CalendarService", code: 0, userInfo: [
                NSLocalizedDescriptionKey: "Calendar not found: \(calendarName)"
            ])
        }

        let start = now.addingTimeInterval(-60 * 60)
        let end = now.addingTimeInterval(12 * 60 * 60)
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: calendars)
        let events = store.events(matching: predicate)
            .sorted { $0.startDate < $1.startDate }

        let zoomEvents = events.filter { isZoomEvent($0) }

        let current = zoomEvents.first { $0.startDate <= now && $0.endDate >= now }
        let next = zoomEvents.first { $0.startDate > now }

        return CalendarZoomStatus(
            isInMeeting: current != nil,
            currentEventTitle: current?.title,
            currentEventID: current?.eventIdentifier,
            nextMeetingStart: next?.startDate,
            nextMeetingTitle: next?.title,
            nextMeetingID: next?.eventIdentifier
        )
    }

    private func requestAccessIfNeeded() async throws {
        let status = EKEventStore.authorizationStatus(for: .event)
        if status == .fullAccess {
            return
        }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            DispatchQueue.main.async {
                if #available(macOS 14.0, *) {
                    self.store.requestFullAccessToEvents { granted, error in
                        if let error {
                            continuation.resume(throwing: error)
                            return
                        }
                        if granted {
                            continuation.resume(returning: ())
                        } else {
                            continuation.resume(throwing: NSError(domain: "CalendarService", code: 1, userInfo: [
                                NSLocalizedDescriptionKey: "Calendar access denied."
                            ]))
                        }
                    }
                } else {
                    self.store.requestAccess(to: .event) { granted, error in
                        if let error {
                            continuation.resume(throwing: error)
                            return
                        }
                        if granted {
                            continuation.resume(returning: ())
                        } else {
                            continuation.resume(throwing: NSError(domain: "CalendarService", code: 1, userInfo: [
                                NSLocalizedDescriptionKey: "Calendar access denied."
                            ]))
                        }
                    }
                }
            }
        }
    }

    private func isZoomEvent(_ event: EKEvent) -> Bool {
        let fields = [event.title, event.location, event.notes, event.url?.absoluteString]
            .compactMap { $0 }
            .joined(separator: " ")
            .lowercased()

        if fields.contains("zoom.us") {
            return true
        }
        if fields.contains("zoom") {
            return true
        }
        return false
    }
}
