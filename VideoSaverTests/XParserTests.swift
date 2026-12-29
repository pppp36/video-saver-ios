import XCTest
@testable import VideoSaver

final class XParserTests: XCTestCase {

    private let fixture = """
    {
      "data": {
        "id": "123456",
        "text": "hello world",
        "note_tweet": null,
        "author_id": "u1",
        "attachments": { "media_keys": ["m1"] }
      },
      "includes": {
        "users": [
          { "id": "u1", "name": "Alice", "username": "alice", "profile_image_url": "https://img.example.com/a.jpg" }
        ],
        "media": [
          {
            "media_key": "m1",
            "type": "video",
            "url": "https://video.twimg.com/thumb.jpg",
            "preview_image_url": "https://video.twimg.com/thumb.jpg",
            "duration_ms": 12000,
            "width": 1080,
            "height": 1920,
            "variants": [
              { "bit_rate": 2000000, "content_type": "video/mp4", "url": "https://video.twimg.com/ext_tw_video/1/1080x1920/abc.mp4" },
              { "bit_rate": 900000, "content_type": "video/mp4", "url": "https://video.twimg.com/ext_tw_video/1/720x1280/def.mp4" },
              { "bit_rate": 3000000, "content_type": "application/x-mpegURL", "url": "https://video.twimg.com/ext_tw_video/1/hls/stream.m3u8" }
            ]
          }
        ]
      }
    }
    """

    func testTweetIDExtraction() {
        XCTAssertEqual(XParser.tweetID(from: URL(string: "https://x.com/user/status/123456")!), "123456")
        XCTAssertEqual(XParser.tweetID(from: URL(string: "https://x.com/i/status/999")!), "999")
        XCTAssertEqual(XParser.tweetID(from: URL(string: "https://twitter.com/u/statuses/777")!), "777")
    }

    func testMakeVideoInfoFiltersToMP4AndDedupes() throws {
        let data = Data(fixture.utf8)
        let response = try JSONDecoder().decode(XAPIResponse.self, from: data)
        let info = try XParser.makeVideoInfo(response, sourceURL: URL(string: "https://x.com/user/status/123456")!)

        XCTAssertEqual(info.platform, .x)
        XCTAssertEqual(info.title, "hello world")
        XCTAssertEqual(info.authorName, "Alice")
        XCTAssertEqual(info.authorHandle, "alice")
        XCTAssertEqual(info.availability, .downloadable)
        XCTAssertEqual(info.durationSeconds, 12.0)

        // HLS 被过滤，只剩两个 MP4。
        XCTAssertEqual(info.assets.count, 2)
        // 按清晰度降序：1080p 在前。
        XCTAssertEqual(info.assets.first?.label, "1080p")
        XCTAssertEqual(info.assets.last?.label, "720p")
        XCTAssertTrue(info.assets.allSatisfy { $0.url.scheme == "https" })
    }

    func testNoVideoThrowsUnavailable() throws {
        let json = """
        { "data": { "id": "1", "text": "no media" }, "includes": { "media": [], "users": [] } }
        """
        let response = try JSONDecoder().decode(XAPIResponse.self, from: Data(json.utf8))
        XCTAssertThrowsError(try XParser.makeVideoInfo(response, sourceURL: URL(string: "https://x.com/u/status/1")!)) { error in
            guard case ParseError.unavailable = error else {
                return XCTFail("expected unavailable, got \(error)")
            }
        }
    }
}
