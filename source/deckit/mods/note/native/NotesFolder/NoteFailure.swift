//
//  NoteFailure.swift
//  NotesFolder
//
//  Created by JSilver on 12/14/26.
//

import Foundation

// The error of the last system call, and an error said as its code where it has one.
enum NoteFailure {
    private static let codes: [POSIXErrorCode: String] = [
        .ENOSPC: "ENOSPC",
        .EDQUOT: "EDQUOT",
        .EIO: "EIO",
        .EACCES: "EACCES",
        .EPERM: "EPERM",
        .EROFS: "EROFS",
        .EFBIG: "EFBIG",
        .ENOENT: "ENOENT",
        .EBUSY: "EBUSY",
        .EINTR: "EINTR"
    ]

    static func last() -> POSIXError {
        POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
    }

    static func code(_ error: any Error) -> String {
        guard let error = error as? POSIXError else { return "\(error)" }
        return codes[error.code] ?? String(cString: strerror(error.code.rawValue))
    }
}
