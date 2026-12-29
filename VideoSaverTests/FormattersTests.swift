import XCTest
@testable import VideoSaver

final class FormattersTests: XCTestCase {
    func testFileSize() {
        XCTAssertEqual(Formatters.fileSize(0), "0 KB")
        XCTAssertTrue(Formatters.fileSize(1024).contains("KB"))
        XCTAssertTrue(Formatters.fileSize(1024 * 1024).contains("MB"))
    }

    func testDuration() {
        XCTAssertEqual(Formatters.duration(125), "2:05")
        XCTAssertNil(Formatters.duration(nil))
        XCTAssertNil(Formatters.duration(0))
    }

    func testSpeed() {
        XCTAssertEqual(Formatters.speed(0), "0 KB/s")
        XCTAssertTrue(Formatters.speed(1024).hasSuffix("/s"))
    }
}
