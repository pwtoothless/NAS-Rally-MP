//
//  CalendarManager.swift
//  NAS Rally
//

import Foundation
import EventKit

/// EventKit wrapper for adding rally events to native iOS System Calendar using write-only access.
class CalendarManager {
    static let shared = CalendarManager()
    private let eventStore = EKEventStore()

    private init() {}

    func addEventToCalendar(
        title: String,
        description: String,
        startDateStr: String?,
        endDateStr: String?,
        completion: ((Bool, String) -> Void)? = nil
    ) {
        let saveAction = { [weak self] in
            guard let self = self else { return }

            let event = EKEvent(eventStore: self.eventStore)
            event.title = title
            event.notes = description.isEmpty ? "NAS Rally Event: \(title)" : description
            event.calendar = self.eventStore.defaultCalendarForNewEvents

            let isoFormatter = ISO8601DateFormatter()
            let dateOnlyFormatter = DateFormatter()
            dateOnlyFormatter.dateFormat = "yyyy-MM-dd"
            dateOnlyFormatter.timeZone = TimeZone.current

            let now = Date()
            let startDate = startDateStr.flatMap { isoFormatter.date(from: $0) ?? dateOnlyFormatter.date(from: $0) } ?? now
            let endDate = endDateStr.flatMap { isoFormatter.date(from: $0) ?? dateOnlyFormatter.date(from: $0) } ?? startDate.addingTimeInterval(3600 * 4)

            event.startDate = startDate
            event.endDate = endDate >= startDate ? endDate : startDate.addingTimeInterval(3600 * 4)

            do {
                try self.eventStore.save(event, span: .thisEvent)
                DispatchQueue.main.async {
                    completion?(true, "Event added to your Calendar.")
                }
            } catch {
                DispatchQueue.main.async {
                    completion?(false, "Failed to save event: \(error.localizedDescription)")
                }
            }
        }

        if #available(iOS 17.0, *) {
            eventStore.requestWriteOnlyAccessToEvents { granted, error in
                if granted && error == nil {
                    saveAction()
                } else {
                    DispatchQueue.main.async {
                        completion?(false, "Calendar write permission denied. Enable Calendar access in iOS Settings to save events.")
                    }
                }
            }
        } else {
            eventStore.requestAccess(to: .event) { granted, error in
                if granted && error == nil {
                    saveAction()
                } else {
                    DispatchQueue.main.async {
                        completion?(false, "Calendar access denied. Enable Calendar access in iOS Settings.")
                    }
                }
            }
        }
    }
}
