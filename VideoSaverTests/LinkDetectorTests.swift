import XCTest
@testable import VideoSaver

final class LinkDetectorTests: XCTestCase {

    func testDetectPlatform() {
        XCTAssertEqual(LinkDetector.detectPlatform(for: URL(string: "https://www.instagram.com/reel/AbCdEf/")!), .instagram)
        XCTAssertEqual(LinkDetector.detectPlatform(for: URL(string: "https://instagr.am/p/AbCdEf/")!), .instagram)
        XCTAssertEqual(LinkDetector.detectPlatform(for: URL(string: "https://www.tiktok.com/@user/video/123456")!), .tiktok)
        XCTAssertEqual(LinkDetector.detectPlatform(for: URL(string: "https://vm.tiktok.com/ZM1234/")!), .tiktok)
        XCTAssertEqual(LinkDetector.detectPlatform(for: URL(string: "https://v.douyin.com/AbCdEf/")!), .douyin)
        XCTAssertEqual(LinkDetector.detectPlatform(for: URL(string: "https://www.douyin.com/video/123456")!), .douyin)
        XCTAssertEqual(LinkDetector.detectPlatform(for: URL(string: "https://x.com/user/status/123456")!), .x)
        XCTAssertEqual(LinkDetector.detectPlatform(for: URL(string: "https://twitter.com/user/status/123456")!), .x)
        XCTAssertEqual(LinkDetector.detectPlatform(for: URL(string: "https://t.co/AbCdEf")!), .x)
        XCTAssertEqual(LinkDetector.detectPlatform(for: URL(string: "https://example.com/video")!), .unknown)
    }

    func testExtractURLFromPlainURL() {
        let url = LinkDetector.extractURL(from: "https://x.com/user/status/123")
        XCTAssertEqual(url?.host, "x.com")
    }

    func testExtractURLFromShareText() {
        let url = LinkDetector.extractURL(from: "看看这个视频 https://www.tiktok.com/@user/video/999 很有意思")
        XCTAssertEqual(url?.host, "www.tiktok.com")
    }

    func testExtractSchemeLessLink() {
        let url = LinkDetector.extractURL(from: "vm.tiktok.com/abc123/")
        XCTAssertEqual(url?.scheme, "https")
        XCTAssertEqual(url?.host, "vm.tiktok.com")
    }

    func testDetectPlatformFromText() {
        XCTAssertEqual(LinkDetector.detectPlatform(fromText: "https://v.douyin.com/xyz/"), .douyin)
        XCTAssertNil(LinkDetector.detectPlatform(fromText: "no link here"))
    }
}
