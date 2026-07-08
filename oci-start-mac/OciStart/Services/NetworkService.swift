import Foundation

enum NetworkError: Error, LocalizedError {
    case unauthorized
    case serverError(String)
    case invalidURL
    case invalidResponse
    case decodingError(Error)
    case networkError(Error)

    var errorDescription: String? {
        switch self {
        case .unauthorized:         return "会话已过期，请重新登录"
        case .serverError(let msg): return msg
        case .invalidURL:           return "服务器地址无效"
        case .invalidResponse:      return "服务器响应无效"
        case .decodingError(let e): return "数据解析失败: \(e.localizedDescription)"
        case .networkError(let e):  return "网络错误: \(e.localizedDescription)"
        }
    }
}

final class NetworkService {
    private let session: URLSession

    init() {
        let config = URLSessionConfiguration.default
        config.httpCookieStorage = HTTPCookieStorage.shared
        config.httpShouldSetCookies = true
        config.httpCookieAcceptPolicy = .always
        config.timeoutIntervalForRequest = 30
        self.session = URLSession(configuration: config)
    }

    // MARK: - Auth

    func fetchLoginPage(baseURL: String) async throws -> String {
        guard let url = URL(string: "\(baseURL)/login") else { throw NetworkError.invalidURL }
        var req = URLRequest(url: url)
        req.setValue("text/html", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.compatData(for: req)
        try checkHTTP(response)
        return String(data: data, encoding: .utf8) ?? ""
    }

    func performLogin(baseURL: String, username: String, encryptedPassword: String,
                      verificationCode: String? = nil, mfaCode: String? = nil) async throws -> LoginSuccessResponse {
        guard let url = URL(string: "\(baseURL)/perform_login") else { throw NetworkError.invalidURL }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.setValue("XMLHttpRequest", forHTTPHeaderField: "X-Requested-With")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        var comps = URLComponents()
        var items = [
            URLQueryItem(name: "username", value: username),
            URLQueryItem(name: "password", value: encryptedPassword)
        ]
        if let vc = verificationCode, !vc.isEmpty { items.append(URLQueryItem(name: "verificationCode", value: vc)) }
        if let mc = mfaCode,          !mc.isEmpty { items.append(URLQueryItem(name: "mfaCode", value: mc)) }
        comps.queryItems = items
        req.httpBody = comps.percentEncodedQuery?.data(using: .utf8)
        let (data, response) = try await session.compatData(for: req)
        if (response as? HTTPURLResponse)?.statusCode == 401 {
            let partial = try? JSONDecoder().decode(LoginSuccessResponse.self, from: data)
            throw NetworkError.serverError(partial?.message ?? "用户名或密码错误")
        }
        return try decode(data)
    }

    func sendVerificationCode(baseURL: String, username: String) async throws {
        guard let url = URL(string: "\(baseURL)/api/send-verification-code") else { throw NetworkError.invalidURL }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("XMLHttpRequest", forHTTPHeaderField: "X-Requested-With")
        req.httpBody = try? JSONEncoder().encode(["username": username])
        let (data, response) = try await session.compatData(for: req)
        guard let http = response as? HTTPURLResponse else { throw NetworkError.invalidResponse }
        if http.statusCode != 200 {
            let msg = String(data: data, encoding: .utf8) ?? "发送失败"
            throw NetworkError.serverError(msg)
        }
    }

    func fetchLoginConfig(baseURL: String) async throws -> (messageEnabled: Bool, mfaEnabled: Bool) {
        async let msgURL = URL(string: "\(baseURL)/api/config/message-enabled")
        async let mfaURL = URL(string: "\(baseURL)/api/config/mfa-enabled")
        guard let mu = try await msgURL, let mfu = try await mfaURL else { return (false, false) }
        let (md, _) = try await session.compatData(from: mu)
        let (mfd, _) = try await session.compatData(from: mfu)
        let msgOn = (try? JSONDecoder().decode(Bool.self, from: md)) ?? false
        let mfaOn = (try? JSONDecoder().decode(Bool.self, from: mfd)) ?? false
        return (msgOn, mfaOn)
    }

    func fetchLoginPageFlags(baseURL: String) async -> LoginPageFlags {
        guard let html = try? await fetchLoginPage(baseURL: baseURL) else { return LoginPageFlags() }
        return LoginPageFlags(
            allowRegister: html.contains("id=\"registerForm\""),
            githubEnabled: html.contains("id=\"githubLoginBtn\""),
            googleEnabled: html.contains("id=\"googleLoginBtn\"")
        )
    }

    func fetchOAuthURL(baseURL: String, provider: String) async throws -> String {
        guard let url = URL(string: "\(baseURL)/api/\(provider)/login/url") else { throw NetworkError.invalidURL }
        var req = URLRequest(url: url)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("XMLHttpRequest", forHTTPHeaderField: "X-Requested-With")
        let (data, response) = try await session.compatData(for: req)
        try checkHTTP(response)
        let resp: GenericResponse<String> = try decode(data)
        guard let oauthURL = resp.data, !oauthURL.isEmpty else {
            throw NetworkError.serverError("未获取到 OAuth 地址")
        }
        return oauthURL
    }

    func sendResetCode(baseURL: String, username: String) async throws {
        guard let url = URL(string: "\(baseURL)/api/send-reset-code") else { throw NetworkError.invalidURL }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("XMLHttpRequest", forHTTPHeaderField: "X-Requested-With")
        req.httpBody = try? JSONEncoder().encode(["username": username])
        let (data, _) = try await session.compatData(for: req)
        let resp = try? JSONDecoder().decode(GenericResponse<String>.self, from: data)
        if resp?.success != true { throw NetworkError.serverError(resp?.message ?? "发送失败") }
    }

    func verifyResetCode(baseURL: String, username: String, code: String) async throws {
        guard let url = URL(string: "\(baseURL)/api/verify-reset-code") else { throw NetworkError.invalidURL }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("XMLHttpRequest", forHTTPHeaderField: "X-Requested-With")
        req.httpBody = try? JSONEncoder().encode(["username": username, "verificationCode": code])
        let (data, _) = try await session.compatData(for: req)
        let resp = try? JSONDecoder().decode(GenericResponse<String>.self, from: data)
        if resp?.success != true { throw NetworkError.serverError(resp?.message ?? "验证失败") }
    }

    func registerFirstUser(baseURL: String, username: String, password: String) async throws {
        guard let url = URL(string: "\(baseURL)/api/register-first-user") else { throw NetworkError.invalidURL }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("XMLHttpRequest", forHTTPHeaderField: "X-Requested-With")
        req.httpBody = try? JSONEncoder().encode(["username": username, "password": password])
        let (data, response) = try await session.compatData(for: req)
        guard let http = response as? HTTPURLResponse else { throw NetworkError.invalidResponse }
        if http.statusCode != 200 {
            let msg = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "注册失败"
            throw NetworkError.serverError(msg)
        }
    }

    func performLogout(baseURL: String) async throws {
        guard let url = URL(string: "\(baseURL)/perform_logout") else { throw NetworkError.invalidURL }
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("XMLHttpRequest", forHTTPHeaderField: "X-Requested-With")
        _ = try await session.compatData(for: req)
        HTTPCookieStorage.shared.cookies?.forEach { HTTPCookieStorage.shared.deleteCookie($0) }
    }

    // MARK: - Dashboard

    func getDashboardStats(baseURL: String) async throws -> DashboardStats {
        let url = try makeURL("\(baseURL)/boot/dashboard-stats")
        let resp: GenericResponse<DashboardStats> = try await get(url)
        guard let data = resp.data else { throw NetworkError.serverError(resp.message ?? "无数据") }
        return data
    }

    // MARK: - Instances

    func getInstances(baseURL: String, page: Int = 0, size: Int = 100) async throws -> InstanceListResponse {
        let url = try makeURL("\(baseURL)/oci/list/json", params: ["page": "\(page)", "size": "\(size)"])
        return try await get(url)
    }

    func startInstance(baseURL: String, instanceId: String) async throws -> ActionResponse {
        return try await post(try makeURL("\(baseURL)/oci/startInstance"), body: ["instanceId": instanceId])
    }

    func stopInstance(baseURL: String, instanceId: String) async throws -> ActionResponse {
        return try await post(try makeURL("\(baseURL)/oci/stopInstance"), body: ["instanceId": instanceId])
    }

    func terminateInstance(baseURL: String, instanceId: String) async throws -> ActionResponse {
        return try await post(try makeURL("\(baseURL)/oci/terminateInstance"), body: ["instanceId": instanceId])
    }

    func changeIP(baseURL: String, instanceDetailId: String) async throws -> ActionResponse {
        let url = try makeURL("\(baseURL)/oci/changeIp", params: ["tenantId": instanceDetailId])
        return try await get(url)
    }

    // MARK: - Tenants

    func getTenants(baseURL: String, page: Int = 0, size: Int = 50, keyword: String? = nil) async throws -> TenantListResponse {
        var params: [String: String] = ["page": "\(page)", "size": "\(size)"]
        if let kw = keyword, !kw.isEmpty { params["keyword"] = kw }
        let url = try makeURL("\(baseURL)/tenants/list/json", params: params)
        return try await get(url)
    }

    func getAllTenants(baseURL: String) async throws -> [Tenant] {
        let url = try makeURL("\(baseURL)/tenants/listAll")
        let list: [Tenant] = try await get(url)
        return list
    }

    func deleteTenant(baseURL: String, tenantId: Int64) async throws -> ActionResponse {
        return try await post(try makeURL("\(baseURL)/tenants/delete"), body: ["id": "\(tenantId)"])
    }

    // MARK: - Object Storage

    func getBuckets(baseURL: String, tenantId: Int64) async throws -> StorageBucketsResponse {
        let url = try makeURL("\(baseURL)/oci/storage/buckets", params: ["tenantId": "\(tenantId)"])
        let resp: GenericResponse<StorageBucketsResponse> = try await get(url)
        return resp.data ?? StorageBucketsResponse(items: [], nextPage: nil)
    }

    func getObjects(baseURL: String, tenantId: Int64, namespace: String, bucketName: String, prefix: String = "") async throws -> StorageObjectsResponse {
        let url = try makeURL("\(baseURL)/oci/storage/objects", params: [
            "tenantId": "\(tenantId)",
            "namespace": namespace,
            "bucketName": bucketName,
            "prefix": prefix
        ])
        let resp: GenericResponse<StorageObjectsResponse> = try await get(url)
        return resp.data ?? StorageObjectsResponse(items: [], nextStartWith: nil)
    }

    func deleteObject(baseURL: String, tenantId: Int64, namespace: String, bucketName: String, objectName: String) async throws -> ActionResponse {
        return try await post(try makeURL("\(baseURL)/oci/storage/object/delete"), body: [
            "tenantId": "\(tenantId)",
            "namespace": namespace,
            "bucketName": bucketName,
            "objectName": objectName
        ])
    }

    func downloadURLForObject(baseURL: String, tenantId: Int64, namespace: String, bucketName: String, objectName: String) -> URL? {
        return try? makeURL("\(baseURL)/oci/storage/object/download", params: [
            "tenantId": "\(tenantId)",
            "namespace": namespace,
            "bucketName": bucketName,
            "objectName": objectName
        ])
    }

    // MARK: - VPS Monitor

    func getVpsInstances(baseURL: String, page: Int = 0, size: Int = 1000) async throws -> InstanceListResponse {
        let url = try makeURL("\(baseURL)/oci/list/json", params: ["page": "\(page)", "size": "\(size)"])
        return try await get(url)
    }

    func pingInstances(baseURL: String) async throws -> ActionResponse {
        return try await post(try makeURL("\(baseURL)/vps/instances/ping"), body: [:])
    }

    func enablePing(baseURL: String, instanceId: String) async throws -> ActionResponse {
        return try await post(try makeURL("\(baseURL)/vps/instances/enablePing"), body: ["instanceId": instanceId])
    }

    func disablePing(baseURL: String, instanceId: String) async throws -> ActionResponse {
        return try await post(try makeURL("\(baseURL)/vps/instances/disablePing"), body: ["instanceId": instanceId])
    }

    // MARK: - Memos

    func getMemos(baseURL: String) async throws -> [Memo] {
        let url = try makeURL("\(baseURL)/api/memos")
        return try await get(url)
    }

    func createMemo(baseURL: String, title: String, content: String) async throws -> Memo {
        let url = try makeURL("\(baseURL)/api/memos")
        return try await postJSON(url, body: ["title": title, "content": content])
    }

    func updateMemo(baseURL: String, id: Int64, title: String, content: String) async throws -> Memo {
        let url = try makeURL("\(baseURL)/api/memos/\(id)")
        return try await putJSON(url, body: ["title": title, "content": content])
    }

    func deleteMemo(baseURL: String, id: Int64) async throws {
        let url = try makeURL("\(baseURL)/api/memos/\(id)")
        _ = try await delete(url)
    }

    // MARK: - API Token

    func getApiTokenStatus(baseURL: String) async throws -> ApiTokenStatus {
        let url = try makeURL("\(baseURL)/api/system/apiTokenStatus")
        let resp: GenericResponse<ApiTokenStatus> = try await get(url)
        return resp.data ?? ApiTokenStatus(token: nil, enabled: false, createdAt: nil, description: nil, tokenName: nil, expiresAt: nil, daysUntilExpiration: nil, hasToken: nil, expirationDays: nil)
    }

    func generateApiToken(baseURL: String, tokenName: String, expirationDays: Int, description: String) async throws -> ApiTokenStatus {
        struct Body: Encodable { let tokenName: String; let expirationDays: Int; let description: String }
        let url = try makeURL("\(baseURL)/api/system/generateApiToken")
        let resp: GenericResponse<ApiTokenStatus> = try await postJSON(url, body: Body(tokenName: tokenName, expirationDays: expirationDays, description: description))
        return resp.data ?? ApiTokenStatus(token: nil, enabled: false, createdAt: nil, description: nil, tokenName: nil, expiresAt: nil, daysUntilExpiration: nil, hasToken: nil, expirationDays: nil)
    }

    func revokeApiToken(baseURL: String) async throws -> ActionResponse {
        return try await post(try makeURL("\(baseURL)/api/system/revokeApiToken"), body: [:])
    }

    // MARK: - System Settings

    func updatePassword(baseURL: String, oldPassword: String, newPassword: String) async throws -> ActionResponse {
        return try await post(try makeURL("\(baseURL)/api/system/updatePassword"), body: [
            "oldPassword": oldPassword,
            "newPassword": newPassword
        ])
    }

    func updateTelegramConfig(baseURL: String, enabled: Bool, botToken: String, chatId: String) async throws -> ActionResponse {
        return try await post(try makeURL("\(baseURL)/api/system/updateTelegramConfig"), body: [
            "enabled": enabled ? "true" : "false",
            "botToken": botToken,
            "chatId": chatId
        ])
    }

    func testTelegram(baseURL: String) async throws -> ActionResponse {
        return try await post(try makeURL("\(baseURL)/api/system/testTgTalk"), body: [:])
    }

    // MARK: - ARM Records

    func getArmData(baseURL: String) async throws -> ArmDataResponse {
        let url = try makeURL("\(baseURL)/resource/arm-data")
        let resp: GenericResponse<ArmDataResponse> = try await get(url)
        return resp.data ?? ArmDataResponse(armRecords: [], regionMap: [:])
    }

    func getMyRegions(baseURL: String) async throws -> [ArmRegionRecord] {
        let url = try makeURL("\(baseURL)/resource/my-regions")
        let resp: GenericResponse<MyRegionsResponse> = try await get(url)
        return resp.data?.hasRecords ?? []
    }

    // MARK: - Boot

    func listRegions(baseURL: String, tenantId: Int64) async throws -> [RegionItem] {
        let url = try makeURL("\(baseURL)/tenants/listRegions", params: ["parentId": "\(tenantId)"])
        return try await get(url)
    }

    func querySystemImages(baseURL: String, tenantId: Int64, shapeType: String) async throws -> [SystemImage] {
        struct Req: Encodable { let tenantId: Int64; let shapeType: String }
        let url = try makeURL("\(baseURL)/tenants/querySystemImages")
        let resp: GenericResponse<[SystemImage]> = try await postJSON(url, body: Req(tenantId: tenantId, shapeType: shapeType))
        return resp.data ?? []
    }

    func saveBootConfig(baseURL: String, params: [String: String]) async throws -> ActionResponse {
        let url = try makeURL("\(baseURL)/tenants/boot/save")
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("XMLHttpRequest", forHTTPHeaderField: "X-Requested-With")
        var comps = URLComponents()
        comps.queryItems = params.map { URLQueryItem(name: $0.key, value: $0.value) }
        req.httpBody = comps.percentEncodedQuery?.data(using: .utf8)
        let (data, response) = try await session.compatData(for: req)
        try checkHTTP(response)
        return try decode(data)
    }

    // MARK: - Header / Common

    func getCurrentUser(baseURL: String) async throws -> UserInfo {
        let url = try makeURL("\(baseURL)/api/userInfo")
        let resp: GenericResponse<UserInfo> = try await get(url)
        guard let data = resp.data else { throw NetworkError.serverError(resp.message ?? "获取用户信息失败") }
        return data
    }

    func getNotifications(baseURL: String, page: Int = 0, size: Int = 10) async throws -> NotificationPage {
        let url = try makeURL("\(baseURL)/api/message/list", params: ["page": "\(page)", "size": "\(size)"])
        let resp: GenericResponse<NotificationPage> = try await get(url)
        return resp.data ?? NotificationPage(content: [], totalPages: 0, totalElements: 0, number: 0)
    }

    func getUnreadCount(baseURL: String) async throws -> Int {
        let url = try makeURL("\(baseURL)/api/message/unread/count")
        let resp: GenericResponse<Int> = try await get(url)
        return resp.data ?? 0
    }

    func markAllNotificationsRead(baseURL: String) async throws {
        _ = try await post(try makeURL("\(baseURL)/api/message/markAllRead"), body: [:]) as ActionResponse
    }

    func markNotificationRead(baseURL: String, id: Int64) async throws {
        _ = try await post(try makeURL("\(baseURL)/api/message/markRead/\(id)"), body: [:]) as ActionResponse
    }

    func checkVersion(baseURL: String) async throws -> VersionCheckResult {
        let url = try makeURL("\(baseURL)/api/version/check")
        let resp: GenericResponse<VersionCheckResult> = try await get(url)
        guard let data = resp.data else { throw NetworkError.serverError("版本检查失败") }
        return data
    }

    // MARK: - Speed Test

    func getOracleEndpoints(baseURL: String) async throws -> [OracleEndpoint] {
        let url = try makeURL("\(baseURL)/api/getOracleEndpoint")
        let resp: GenericResponse<[OracleEndpoint]> = try await get(url)
        return resp.data ?? []
    }

    func getCurrentIp(baseURL: String) async throws -> String {
        let url = try makeURL("\(baseURL)/api/getCurrentIp")
        let resp: GenericResponse<String> = try await get(url)
        return resp.data ?? "—"
    }

    // MARK: - Region Subscription

    func getSubscribedRegions(baseURL: String, tenantId: Int64) async throws -> [SubscribedRegion] {
        let url = try makeURL("\(baseURL)/tenants/subscribedRegions", params: ["tenantId": "\(tenantId)"])
        let resp: GenericResponse<[SubscribedRegion]> = try await get(url)
        return resp.data ?? []
    }

    func getAvailableRegions(baseURL: String, tenantId: Int64) async throws -> [AvailableRegion] {
        let url = try makeURL("\(baseURL)/tenants/allRegion", params: ["tenantId": "\(tenantId)"])
        let resp: GenericResponse<[AvailableRegion]> = try await get(url)
        return resp.data ?? []
    }

    func subscribeRegion(baseURL: String, tenantId: Int64, regionKey: String) async throws -> ActionResponse {
        return try await post(try makeURL("\(baseURL)/tenants/subscribeRegion"), body: [
            "tenantId": "\(tenantId)", "regionKey": regionKey
        ])
    }

    func syncTenant(baseURL: String, tenantId: Int64) async throws -> ActionResponse {
        return try await post(try makeURL("\(baseURL)/tenants/sync"), body: ["tenantId": "\(tenantId)"])
    }

    func getTenantDetails(baseURL: String, page: Int = 0, size: Int = 100) async throws -> [TenantDetail] {
        let url = try makeURL("\(baseURL)/tenants/regionList/json", params: ["page": "\(page)", "size": "\(size)"])
        let resp: GenericResponse<[TenantDetail]> = try await get(url)
        return resp.data ?? []
    }

    // MARK: - AI Model Config

    func getAiTenants(baseURL: String) async throws -> [AiTenant] {
        let url = try makeURL("\(baseURL)/system/ai/tenants")
        return try await get(url)
    }

    func fetchChatModels(baseURL: String, tenantId: String) async throws -> [AiChatModel] {
        let url = try makeURL("\(baseURL)/ai/models", params: ["tenantId": tenantId])
        let resp: AiChatModelsResponse = try await get(url)
        return resp.models ?? []
    }

    func getAiModelsByTenant(baseURL: String, tenantId: String) async throws -> [AiModel] {
        let url = try makeURL("\(baseURL)/system/ai/modelsByTenant", params: ["tenantId": tenantId])
        return try await get(url)
    }

    func getAiConfigs(baseURL: String) async throws -> [AiModelConfig] {
        let url = try makeURL("\(baseURL)/system/telegramAiConfigs")
        return try await get(url)
    }

    private struct AddAiConfigBody: Encodable {
        let tenantId: String; let modelId: String; let modelName: String
        let provider: String; let enabled: Bool; let cloudType: Int; let userName: String
    }

    func addAiModelConfig(baseURL: String, tenantId: String, model: AiModel) async throws -> ActionResponse {
        let body = AddAiConfigBody(tenantId: tenantId, modelId: model.id,
            modelName: model.name ?? "", provider: model.provider ?? "",
            enabled: true, cloudType: 1, userName: model.userName ?? "")
        return try await postJSON(try makeURL("\(baseURL)/system/updateTelegramAiConfig"), body: body)
    }

    private struct ToggleAiConfigBody: Encodable { let id: Int64; let enabled: Bool }

    func toggleAiModelConfig(baseURL: String, id: Int64, enabled: Bool) async throws -> ActionResponse {
        return try await postJSON(try makeURL("\(baseURL)/system/updateTelegramAiConfig"),
                                  body: ToggleAiConfigBody(id: id, enabled: enabled))
    }

    private struct BatchToggleBody: Encodable { let enabled: Bool }

    func batchToggleAiConfigs(baseURL: String, enabled: Bool) async throws -> ActionResponse {
        return try await postJSON(try makeURL("\(baseURL)/system/batchToggleTelegramAiConfigs"),
                                  body: BatchToggleBody(enabled: enabled))
    }

    func deleteAiModelConfig(baseURL: String, id: Int64) async throws {
        _ = try await delete(try makeURL("\(baseURL)/system/deleteTelegramAiConfig/\(id)"))
    }

    // MARK: - Cloudflare DNS

    func getCfZones(baseURL: String) async throws -> [CfZone] {
        let url = try makeURL("\(baseURL)/dns/cloudflare/api/zones")
        let resp: GenericResponse<[CfZone]> = try await get(url)
        return resp.data ?? []
    }

    func getCfDnsRecords(baseURL: String, zoneId: String, page: Int = 0, size: Int = 20,
                         searchName: String? = nil, searchContent: String? = nil) async throws -> CfDnsRecordsPage {
        var params: [String: String] = ["zoneId": zoneId, "page": "\(page)", "size": "\(size)"]
        if let n = searchName, !n.isEmpty { params["searchName"] = n }
        if let c = searchContent, !c.isEmpty { params["searchContent"] = c }
        let url = try makeURL("\(baseURL)/dns/cloudflare/api/records", params: params)
        let resp: GenericResponse<CfDnsRecordsPage> = try await get(url)
        return resp.data ?? CfDnsRecordsPage(content: [], currentPage: 0, totalPages: 1, totalElements: 0, size: size)
    }

    private struct CfAddRecordBody: Encodable {
        let zoneId: String; let type: String; let name: String
        let content: String; let ttl: Int; let proxied: Bool
    }

    func addCfDnsRecord(baseURL: String, zoneId: String, type: String, name: String,
                        content: String, ttl: Int, proxied: Bool) async throws -> ActionResponse {
        let body = CfAddRecordBody(zoneId: zoneId, type: type, name: name, content: content, ttl: ttl, proxied: proxied)
        return try await postJSON(try makeURL("\(baseURL)/dns/cloudflare/api/records"), body: body)
    }

    private struct CfUpdateRecordBody: Encodable {
        let content: String; let recordType: String; let recordName: String
        let ttl: Int; let zoneId: String; let proxied: Bool
    }

    func updateCfDnsRecord(baseURL: String, recordId: String, zoneId: String, content: String,
                           recordType: String, recordName: String, ttl: Int, proxied: Bool) async throws -> ActionResponse {
        let body = CfUpdateRecordBody(content: content, recordType: recordType, recordName: recordName,
                                      ttl: ttl, zoneId: zoneId, proxied: proxied)
        return try await putJSON(try makeURL("\(baseURL)/dns/cloudflare/api/records/\(recordId)"), body: body)
    }

    func deleteCfDnsRecord(baseURL: String, recordId: String, zoneId: String) async throws -> ActionResponse {
        let url = try makeURL("\(baseURL)/dns/cloudflare/api/records/\(recordId)", params: ["zoneId": zoneId])
        var req = URLRequest(url: url)
        req.httpMethod = "DELETE"
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("XMLHttpRequest", forHTTPHeaderField: "X-Requested-With")
        let (data, response) = try await session.compatData(for: req)
        try checkHTTP(response)
        return try decode(data)
    }

    private struct CfSyncBody: Encodable { let zoneId: String; let domainName: String }

    func syncCfZone(baseURL: String, zoneId: String, zoneName: String) async throws -> ActionResponse {
        let body = CfSyncBody(zoneId: zoneId, domainName: zoneName)
        return try await postJSON(try makeURL("\(baseURL)/dns/cloudflare/api/zones/\(zoneId)/sync"), body: body)
    }

    func getCfConfig(baseURL: String) async throws -> CloudflareConfig {
        let url = try makeURL("\(baseURL)/api/system/cloudflareConfig")
        let resp: GenericResponse<CloudflareConfig> = try await get(url)
        return resp.data ?? CloudflareConfig(enabled: false, apiToken: nil, email: nil)
    }

    private struct CfConfigBody: Encodable { let enabled: Bool; let apiToken: String; let email: String }

    func saveCfConfig(baseURL: String, enabled: Bool, apiToken: String, email: String) async throws -> ActionResponse {
        let body = CfConfigBody(enabled: enabled, apiToken: apiToken, email: email)
        return try await postJSON(try makeURL("\(baseURL)/api/system/updateCloudflareConfig"), body: body)
    }

    private struct CfTestBody: Encodable { let apiToken: String; let email: String }

    func testCfConnection(baseURL: String, apiToken: String, email: String) async throws -> ActionResponse {
        let body = CfTestBody(apiToken: apiToken, email: email)
        return try await postJSON(try makeURL("\(baseURL)/api/system/testCloudflareConnection"), body: body)
    }

    // MARK: - Generic HTTP helpers

    func get<T: Decodable>(_ url: URL) async throws -> T {
        var req = URLRequest(url: url)
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("XMLHttpRequest", forHTTPHeaderField: "X-Requested-With")
        do {
            let (data, response) = try await session.compatData(for: req)
            try checkHTTP(response)
            return try decode(data)
        } catch let e as NetworkError { throw e }
        catch { throw NetworkError.networkError(error) }
    }

    func post<T: Decodable>(_ url: URL, body: [String: String]) async throws -> T {
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("XMLHttpRequest", forHTTPHeaderField: "X-Requested-With")
        req.httpBody = try? JSONEncoder().encode(body)
        do {
            let (data, response) = try await session.compatData(for: req)
            try checkHTTP(response)
            return try decode(data)
        } catch let e as NetworkError { throw e }
        catch { throw NetworkError.networkError(error) }
    }

    func postJSON<T: Decodable, B: Encodable>(_ url: URL, body: B) async throws -> T {
        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("XMLHttpRequest", forHTTPHeaderField: "X-Requested-With")
        req.httpBody = try? JSONEncoder().encode(body)
        do {
            let (data, response) = try await session.compatData(for: req)
            try checkHTTP(response)
            return try decode(data)
        } catch let e as NetworkError { throw e }
        catch { throw NetworkError.networkError(error) }
    }

    func putJSON<T: Decodable, B: Encodable>(_ url: URL, body: B) async throws -> T {
        var req = URLRequest(url: url)
        req.httpMethod = "PUT"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("application/json", forHTTPHeaderField: "Accept")
        req.setValue("XMLHttpRequest", forHTTPHeaderField: "X-Requested-With")
        req.httpBody = try? JSONEncoder().encode(body)
        do {
            let (data, response) = try await session.compatData(for: req)
            try checkHTTP(response)
            return try decode(data)
        } catch let e as NetworkError { throw e }
        catch { throw NetworkError.networkError(error) }
    }

    private func delete(_ url: URL) async throws -> Data {
        var req = URLRequest(url: url)
        req.httpMethod = "DELETE"
        req.setValue("XMLHttpRequest", forHTTPHeaderField: "X-Requested-With")
        do {
            let (data, response) = try await session.compatData(for: req)
            try checkHTTP(response)
            return data
        } catch let e as NetworkError { throw e }
        catch { throw NetworkError.networkError(error) }
    }

    func checkHTTP(_ response: URLResponse) throws {
        guard let http = response as? HTTPURLResponse else { throw NetworkError.invalidResponse }
        if http.statusCode == 401 || http.statusCode == 302 { throw NetworkError.unauthorized }
    }

    func decode<T: Decodable>(_ data: Data) throws -> T {
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch {
            if let html = String(data: data, encoding: .utf8), html.contains("<html") {
                throw NetworkError.unauthorized
            }
            throw NetworkError.decodingError(error)
        }
    }

    func makeURL(_ base: String, params: [String: String] = [:]) throws -> URL {
        guard var comps = URLComponents(string: base) else { throw NetworkError.invalidURL }
        if !params.isEmpty {
            comps.queryItems = params.map { URLQueryItem(name: $0.key, value: $0.value) }
        }
        guard let url = comps.url else { throw NetworkError.invalidURL }
        return url
    }
}

// Helper for decoding arbitrary JSON values
struct AnyCodable: Codable {
    let value: Any

    init(_ value: Any) { self.value = value }

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let v = try? container.decode(Bool.self) { value = v }
        else if let v = try? container.decode(Int.self) { value = v }
        else if let v = try? container.decode(Double.self) { value = v }
        else if let v = try? container.decode(String.self) { value = v }
        else if let v = try? container.decode([String: AnyCodable].self) { value = v.mapValues { $0.value } }
        else if let v = try? container.decode([AnyCodable].self) { value = v.map { $0.value } }
        else { value = NSNull() }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch value {
        case let v as Bool:   try container.encode(v)
        case let v as Int:    try container.encode(v)
        case let v as Double: try container.encode(v)
        case let v as String: try container.encode(v)
        default: try container.encodeNil()
        }
    }
}
