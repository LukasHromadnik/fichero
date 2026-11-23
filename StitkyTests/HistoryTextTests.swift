import XCTest
@testable import Stitky

final class HistoryTextTests: XCTestCase {
    func testDeleteAllMessagePluralizesCzech() {
        XCTAssertEqual(HistoryText.deleteAllMessage(count: 1),
                       "Smaže se 1 štítek na všech zařízeních s tímto iCloudem. Nejde to vrátit.")
        XCTAssertEqual(HistoryText.deleteAllMessage(count: 3),
                       "Smažou se všechny 3 štítky na všech zařízeních s tímto iCloudem. Nejde to vrátit.")
        XCTAssertEqual(HistoryText.deleteAllMessage(count: 7),
                       "Smaže se všech 7 štítků na všech zařízeních s tímto iCloudem. Nejde to vrátit.")
    }
}
