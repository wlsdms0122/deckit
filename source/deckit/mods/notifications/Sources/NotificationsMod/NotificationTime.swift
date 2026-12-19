//
//  NotificationTime.swift
//  NotificationsMod
//
//  Created by JSilver on 12/18/26.
//

import Foundation

// When a notification was posted, as much as the clock beside it does not already say, as the page's row tells it:
// the time for today, the weekday and time for the six days before, the date beyond, with the year when it is not
// this one.
enum NotificationTime {
    // `posted` in milliseconds since 1970.
    static func text(_ posted: Double, now: Date = Date()) -> String {
        let date = Date(timeIntervalSince1970: posted / 1000)
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: now)
        let weekAgo = calendar.date(byAdding: .day, value: -6, to: today) ?? today
        if date >= today {
            return date.formatted(.dateTime.hour().minute())
        }
        if date >= weekAgo {
            return date.formatted(.dateTime.weekday(.abbreviated).hour().minute())
        }
        if calendar.component(.year, from: date) == calendar.component(.year, from: now) {
            return date.formatted(.dateTime.month(.abbreviated).day())
        }
        return date.formatted(.dateTime.month(.abbreviated).day().year())
    }
}
