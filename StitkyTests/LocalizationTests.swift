import XCTest
@testable import Stitky

/// The suite runs in Czech (see `project.yml`), so the other tests pin the Czech copy;
/// these check the English side of the catalogs.
final class LocalizationTests: XCTestCase {
    private func bundle(_ language: String) throws -> Bundle {
        let path = try XCTUnwrap(Bundle.main.path(forResource: language, ofType: "lproj"), "\(language).lproj")
        return try XCTUnwrap(Bundle(path: path))
    }

    func testSuiteRunsInCzech() {
        XCTAssertEqual(Bundle.main.preferredLocalizations.first, "cs")
    }

    func testOtherLanguagesFallBackToEnglish() {
        XCTAssertEqual(Set(Bundle.main.localizations).subtracting(["Base"]), ["en", "cs"])
        XCTAssertEqual(Bundle.main.developmentLocalization, "en")
        XCTAssertEqual(Bundle.preferredLocalizations(from: Bundle.main.localizations, forPreferences: ["cs-CZ"]), ["cs"])
    }

    func testAppName() throws {
        for (language, name) in [("en", "Fichero Labels"), ("cs", "Fichero Štítky")] {
            XCTAssertEqual(try bundle(language).localizedString(forKey: "CFBundleDisplayName", value: nil, table: "InfoPlist"), name)
        }
    }

    func testEnglishPlural() throws {
        let format = try bundle("en").localizedString(
            forKey: "This deletes all %lld labels on all devices using this iCloud account. This can’t be undone.", value: nil, table: nil)
        let en = Locale(identifier: "en_US")
        XCTAssertEqual(String(format: format, locale: en, 1),
                       "This deletes 1 label on all devices using this iCloud account. This can’t be undone.")
        XCTAssertEqual(String(format: format, locale: en, 5),
                       "This deletes all 5 labels on all devices using this iCloud account. This can’t be undone.")
    }

    /// One English word, two Czech ones: these need their own keys.
    func testSharedEnglishWords() throws {
        let cs = try bundle("cs"), en = try bundle("en")
        for (key, czech, english) in [("queue.tab", "Fronta", "Queue"), ("queue.add", "Do fronty", "Queue"),
                                      ("size.text", "Velikost", "Size"), ("size.label", "Rozměr", "Size")] {
            XCTAssertEqual(cs.localizedString(forKey: key, value: nil, table: nil), czech)
            XCTAssertEqual(en.localizedString(forKey: key, value: nil, table: nil), english)
        }
    }

    /// Numbers follow the system (the suite runs with the Czech region).
    @MainActor func testNumbersUseSystemFormat() {
        func plain(_ s: String) -> String { s.replacingOccurrences(of: "\u{a0}", with: " ") }
        XCTAssertEqual(plain(BlockEditorCard.format(3.84)), "3,8 mm")
        XCTAssertEqual(plain(BlockEditorCard.format(4)), "4 mm")
    }
}
