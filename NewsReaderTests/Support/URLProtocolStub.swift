import Foundation

/// Intercepts requests made through a `URLSession` configured with it,
/// letting tests drive the real `NewsAPIHTTPClient` without touching the network.
final class URLProtocolStub: URLProtocol, @unchecked Sendable {
    enum Response: Sendable {
        case http(statusCode: Int, body: String)
        case failure(URLError.Code)
    }

    private static let state = Locked<(response: Response?, requests: [URLRequest])>((nil, []))

    static func stub(_ response: Response) {
        state.withValue { $0 = (response, []) }
    }

    static var recordedRequests: [URLRequest] { state.current.requests }

    static func makeSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [URLProtocolStub.self]
        return URLSession(configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let response = Self.state.withValue { state -> Response? in
            state.requests.append(request)
            return state.response
        }

        switch response {
        case .http(let statusCode, let body):
            let httpResponse = HTTPURLResponse(url: request.url!, statusCode: statusCode, httpVersion: "HTTP/1.1", headerFields: nil)!
            client?.urlProtocol(self, didReceive: httpResponse, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(body.utf8))
            client?.urlProtocolDidFinishLoading(self)
        case .failure(let code):
            client?.urlProtocol(self, didFailWithError: URLError(code))
        case nil:
            client?.urlProtocol(self, didFailWithError: URLError(.unknown))
        }
    }

    override func stopLoading() {}
}
