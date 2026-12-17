//
//  Hangul.swift
//  DeckitKit
//
//  Created by JSilver on 12/17/26.
//

// The syllables and consonants of Hangul as matching reads them.
enum Hangul {
    private static let initials = Array("ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ".unicodeScalars)
    private static let syllableStart: UInt32 = 0xAC00
    private static let syllablesPerInitial: UInt32 = 588
    private static let finalCount: UInt32 = 28
    // A syllable being typed borrows the next one's first consonant ("브라" passes through "블"), so a last final
    // consonant is also tried let go. By the final's index: the final left on the syllable, and the consonant
    // starting the next. A double final splits as the keyboard splits it.
    private static let finalsKept: [UInt32] = [
        0, 0, 0, 1, 0, 4, 4, 0, 0, 8, 8, 8, 8, 8, 8, 8, 0, 0, 17, 0, 0, 0, 0, 0, 0, 0, 0, 0
    ]
    private static let nextInitials = Array(" ㄱㄲㅅㄴㅈㅎㄷㄹㄱㅁㅂㅅㅌㅍㅎㅁㅂㅅㅅㅆㅇㅈㅊㅋㅌㅍㅎ".unicodeScalars)

    static func isSyllable(_ letter: Unicode.Scalar) -> Bool {
        letter >= "가" && letter <= "힣"
    }

    static func isJamo(_ letter: Unicode.Scalar) -> Bool {
        letter >= "ㄱ" && letter <= "ㅎ"
    }

    static func initial(of syllable: Unicode.Scalar) -> Unicode.Scalar {
        initials[Int((syllable.value - syllableStart) / syllablesPerInitial)]
    }

    // `word` with its last syllable's final consonant let go to start a next syllable, nil where it ends in none.
    static func letGoFinal(_ word: [Unicode.Scalar]) -> [Unicode.Scalar]? {
        guard let last = word.last, isSyllable(last) else { return nil }
        let offset = last.value - syllableStart
        let final = offset % finalCount
        guard final > 0, let kept = Unicode.Scalar(syllableStart + offset - final + finalsKept[Int(final)]) else {
            return nil
        }

        return Array(word.dropLast()) + [kept, nextInitials[Int(final)]]
    }
}
