//
//  LanguageCheck.swift
//  PDFViewer
//

import Foundation
import NaturalLanguage

/// Finds out whether the model can read a text before sending it.
enum LanguageCheck {
    static func check(_ text: String, with client: any LanguageModelClient) async throws {
        guard let language = clearLanguage(of: text), await !client.supports(Locale.Language(identifier: language)) else { return }
        throw AIError.unsupportedLanguage(name(of: language))
    }

    static func name(of language: String) -> String? {
        Locale(identifier: "en").localizedString(forIdentifier: language)
    }

    /// Nil when it isn't clear. Better to try than to turn away a text that would have worked:
    /// short texts, code and lists of names are easily mistaken for another language.
    static func clearLanguage(of text: String) -> String? {
        let sample = String(text.prefix(4000))
        let letters = sample.unicodeScalars.filter(\.properties.isAlphabetic)
        guard letters.count >= 4 else { return nil }
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(sample)
        guard let (language, confidence) = recognizer.languageHypotheses(withMaximum: 1).first, language != .undetermined else { return nil }

        // Greek, Arabic, Bangla and so on can be told by their letters alone.
        let latin = letters.count { $0.value < 0x0250 }
        let isOtherScript = latin * 2 < letters.count
        guard isOtherScript ? confidence > 0.5 : (letters.count >= 200 && confidence > 0.9) else { return nil }
        return language.rawValue
    }
}
