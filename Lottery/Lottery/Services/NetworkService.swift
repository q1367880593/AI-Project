import Foundation

enum NetworkError: LocalizedError {
    case badResponse
    case apiError(String)
    case noData

    var errorDescription: String? {
        switch self {
        case .badResponse: return "服务器响应异常"
        case .apiError(let msg): return "接口错误：\(msg)"
        case .noData: return "未获取到开奖数据"
        }
    }
}

/// 中国体彩网官方数据接口（超级大乐透 gameNo=85）
final class NetworkService {

    static let shared = NetworkService()

    private static let endpoint = "https://webapi.sporttery.cn/gateway/lottery/getHistoryPageListV1.qry"
    private static let gameNo = 85

    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 20
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: config)
    }

    /// 分页拉取开奖记录（按开奖时间倒序）
    func fetchDraws(page: Int, pageSize: Int = 30) async throws -> (draws: [DrawResult], totalPages: Int) {
        var components = URLComponents(string: Self.endpoint)!
        components.queryItems = [
            URLQueryItem(name: "gameNo", value: "\(Self.gameNo)"),
            URLQueryItem(name: "provinceId", value: "0"),
            URLQueryItem(name: "pageSize", value: "\(pageSize)"),
            URLQueryItem(name: "isVerify", value: "1"),
            URLQueryItem(name: "pageNo", value: "\(page)"),
        ]
        var request = URLRequest(url: components.url!)
        // 官方接口有 WAF 防护，必须携带浏览器请求头
        request.setValue("Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36", forHTTPHeaderField: "User-Agent")
        request.setValue("https://www.lottery.gov.cn/", forHTTPHeaderField: "Referer")
        request.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw NetworkError.badResponse
        }
        let api = try JSONDecoder().decode(APIResponse.self, from: data)
        guard api.success else { throw NetworkError.apiError(api.errorCode) }
        let draws = api.value.list.compactMap(\.toDrawResult)
        return (draws, api.value.pages)
    }

    /// 拉取最新一期开奖
    func fetchLatestDraw() async throws -> DrawResult {
        let (draws, _) = try await fetchDraws(page: 1, pageSize: 1)
        guard let first = draws.first else { throw NetworkError.noData }
        return first
    }
}
