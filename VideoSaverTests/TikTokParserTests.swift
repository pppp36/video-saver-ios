import XCTest
@testable import VideoSaver

final class TikTokParserTests: XCTestCase {

    private let fixture = """
    {
      "title": "My great video",
      "author_name": "Bob",
      "author_unique_id": "bob123",
      "thumbnail_url": "http://p19-sign.tiktokcdn.com/thumb.jpg",
      "html": "<blockquote>...</blockquote>",
      "provider_name": "TikTok"
    }
    """

    func testMakeVideoInfoMetadataOnly() throws {
        let object = try JSONDecoder().decode(TikTokOEmbedResponse.self, from: Data(fixture.utf8))
        let info = TikTokParser.makeVideoInfo(object, sourceURL: URL(string: "https://www.tiktok.com/@bob/video/1")!)

        XCTAssertEqual(info.platform, .tiktok)
        XCTAssertEqual(info.title, "My great video")
        XCTAssertEqual(info.authorName, "Bob")
        XCTAssertEqual(info.authorHandle, "bob123")
        XCTAssertEqual(info.availability, .metadataOnly)
        XCTAssertTrue(info.assets.isEmpty)
        // 缩略图 http 会被规范化为 https。
        XCTAssertEqual(info.thumbnailURL?.scheme, "https")
    }

    func testEmptyFieldsFallback() throws {
        let object = TikTokOEmbedResponse(
            title: "  ",
            authorName: nil,
            authorUniqueID: nil,
            authorURL: nil,
            thumbnailURL: nil,
            html: nil,
            width: nil,
            height: nil,
            providerName: nil
        )
        let info = TikTokParser.makeVideoInfo(object, sourceURL: URL(string: "https://www.tiktok.com/@bob/video/1")!)
        XCTAssertEqual(info.title, "TikTok 视频")
        XCTAssertEqual(info.authorName, "未知作者")
        XCTAssertNil(info.thumbnailURL)
    }
}
