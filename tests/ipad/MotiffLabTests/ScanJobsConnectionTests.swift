import XCTest
@testable import MotiffLab

/// The real cause, not «не отвечает» (v1.8 с-1, с-2): no connection on this iPad, a server waking behind its gateway, an
/// upload sent again only while nothing of it reached the server, the result's fetch asked again, the state's asks saying
/// the server wakes, and a pause or stop between the sends; against the stub server of `ScanJobsTests`.
extension ScanJobsTests {
    /// A request that fails with `code` in place of an answer.
    func failing(_ code: URLError.Code) -> StubAPI.Answer {
        var answer = ScanSupport.answer(200, "")
        answer.failure = code
        return answer
    }

    func off_testNoConnectionOnThisIPadIsSaidAsSuchNotAsAServerThatDoesNotAnswer() async {
        StubAPI.reset()
        let health = await ScanServer.health(server, session: StubAPI.session())
        XCTAssertEqual(health.map(\.engine), .failure(.offline), "the stub fails as a missing connection does")
        XCTAssertEqual(ScanServer.problem(URLError(.notConnectedToInternet), address: server), .offline)
        XCTAssertEqual(ScanServer.problem(URLError(.cannotConnectToHost), address: server), .unreachable(server))
        XCTAssertEqual(ScanServer.problem(URLError(.timedOut), address: server), .slow)
        XCTAssertEqual(ScanProblem.offline.text(russian), "Нет связи с интернетом. Проверьте подключение и попробуйте ещё раз.")
        XCTAssertEqual(ScanProblem.offline.text(english), "No internet connection. Check the connection and try again.")
        XCTAssertEqual(ScanProblem.signInAgain.text(russian), "Войдите снова: вход на этом iPad истёк.")
        XCTAssertEqual(ScanProblem.signInAgain.text(english), "Sign in again: the sign-in on this iPad has expired.")
        XCTAssertFalse(ScanProblem.offline.failsOnlyItsPage, "every page after would meet it")
        XCTAssertFalse(ScanProblem.signInAgain.failsOnlyItsPage)
        XCTAssertEqual(ScanProblem.signInAgain.on(page: 2), .signInAgain)
    }

    func off_testAServerWakingBehindItsGatewayIsAskedAgainNotTakenForNoScanServer() async {
        StubAPI.reset(["http://scan.test/health": ScanSupport.answer(503, "upstream connect error")])
        let awake = jobServer

        let health = await ScanServer.health(server, session: StubAPI.session(), pause: { _ in StubAPI.answer(["http://scan.test/health": awake]) })

        XCTAssertEqual(health.map(\.takesJobs), .success(true), "a 503 while it starts is not «not a scan server»")
        XCTAssertEqual(ScanSupport.sent("GET", "health"), 2, "asked again once after the pause")
    }

    func off_testAnUploadTheRestartingServerDidNotTakeIsSentAgainButNotOneThatTimedOut() async {
        StubAPI.reset(["POST http://scan.test/jobs": ScanSupport.answer(503, "{}")])
        var pauses: [Double] = []

        let sent = await ScanServer.submitJob(fileName: "a.pdf", data: notAPdf, pages: [1], to: target, pause: { seconds in
            pauses.append(seconds)
            StubAPI.answer(["POST http://scan.test/jobs": ScanSupport.answer(202, #"{"id": "j1"}"#)])
        })

        XCTAssertEqual(sent, .success("j1"))
        XCTAssertEqual(pauses, [5])

        StubAPI.reset(["POST http://scan.test/jobs": failing(.timedOut)])
        let timedOut = await ScanServer.submitJob(fileName: "a.pdf", data: notAPdf, pages: [1], to: target, pause: { _ in XCTFail("not sent again") })

        XCTAssertEqual(timedOut, .failure(.unreachable(server)))
        XCTAssertEqual(ScanSupport.sent("POST", "jobs"), 1, "the server may have taken it: no second job")

        StubAPI.reset(["POST http://scan.test/jobs": ScanSupport.answer(503, "{}")])
        pauses = []
        let asleep = await ScanServer.submitJob(fileName: "a.pdf", data: notAPdf, pages: [1], to: target, pause: { pauses.append($0) })

        XCTAssertEqual(asleep, .failure(.unreachable(server)), "only after the asks again does it not answer")
        XCTAssertEqual(pauses, [5, 10, 20, 40])

        // A job is not idempotent: once anything may have reached the server, the upload is not sent again.
        for (name, answer) in [("504", ScanSupport.answer(504, "")), ("500", ScanSupport.answer(500, "{}")), ("connection lost", failing(.networkConnectionLost))] {
            StubAPI.reset(["POST http://scan.test/jobs": answer])
            _ = await ScanServer.submitJob(fileName: "a.pdf", data: notAPdf, pages: [1], to: target, pause: { _ in XCTFail("\(name): not sent again") })
            XCTAssertEqual(ScanSupport.sent("POST", "jobs"), 1, name)
        }
        StubAPI.reset(["POST http://scan.test/jobs": ScanSupport.answer(504, "")])
        let gateway = await ScanServer.submitJob(fileName: "a.pdf", data: notAPdf, pages: [1], to: target, pause: { _ in })
        XCTAssertEqual(gateway, .failure(.unreachable(server)))

        StubAPI.reset(["POST http://scan.test/jobs": failing(.cannotConnectToHost)])
        pauses = []
        let unreached = await ScanServer.submitJob(fileName: "a.pdf", data: notAPdf, pages: [1], to: target, pause: { pauses.append($0) })
        XCTAssertEqual(unreached, .failure(.unreachable(server)))
        XCTAssertEqual(pauses.count, ScanJobs.mostMisses, "nothing reached the server: sent again")
    }

    func off_testAPauseOrStopBetweenTheSendsEndsThemWithoutAnotherRequest() async {
        StubAPI.reset(["POST http://scan.test/jobs": ScanSupport.answer(503, "{}")])
        var stopped = false

        let upload = await ScanServer.submitJob(fileName: "a.pdf", data: notAPdf, pages: [1], to: target, wanted: { !stopped }, pause: { _ in stopped = true })

        XCTAssertEqual(upload, .failure(.stopped), "not «не отвечает» over the player's pause")
        XCTAssertEqual(ScanSupport.sent("POST", "jobs"), 1, "no job made after Stop")

        StubAPI.reset(["http://scan.test/jobs/j1": status("done"), "http://scan.test/jobs/j1/result": ScanSupport.answer(503, "")])
        stopped = false
        let fetch = await ScanServer.readByJob(
            fileName: "a.pdf", data: notAPdf, pages: 2, to: target, job: ScanJobRecord(id: "j1", pages: [1, 2]),
            wanted: { !stopped }, pause: { _ in stopped = true }
        )

        guard case .failure(.stopped)? = fetch else { return XCTFail("stopped: \(String(describing: fetch))") }
        XCTAssertEqual(ScanSupport.sent("GET", "jobs/j1/result"), 1)
    }

    func off_testOneMissedFetchOfTheResultIsAskedAgainAndAServerThatStopsAnsweringMidJobIsWaking() async {
        StubAPI.reset(["http://scan.test/jobs/j1": ScanSupport.answer(503, "")])
        var heard: [String] = []
        var pauses: [Double] = []

        let outcome = await ScanServer.readByJob(
            fileName: "a.pdf", data: notAPdf, pages: 2, to: target, job: ScanJobRecord(id: "j1", pages: [1, 2]), hear: { heard.append($0.state) },
            pause: { seconds in
                pauses.append(seconds)
                switch pauses.count {
                case 1: StubAPI.answer(["http://scan.test/jobs/j1": self.status("done"), "http://scan.test/jobs/j1/result": ScanSupport.answer(502, "")])
                default: StubAPI.answer(["http://scan.test/jobs/j1/result": self.result])
                }
            }
        )

        guard case .success? = outcome else { return XCTFail("read: \(String(describing: outcome))") }
        XCTAssertEqual(heard, ["waking", "done"], "a 503 while asking says the server wakes, until it answers")
        XCTAssertEqual(pauses, [5, 5], "the state asked again after the 503, the result after its 502")
        XCTAssertEqual(ScanSupport.sent("GET", "jobs/j1/result"), 2)

        StubAPI.reset(["http://scan.test/jobs/j1": status("done"), "http://scan.test/jobs/j1/result": failing(.cannotConnectToHost)])
        let gone = await ScanServer.readByJob(fileName: "a.pdf", data: notAPdf, pages: 2, to: target, job: ScanJobRecord(id: "j1", pages: [1, 2]), pause: { _ in })

        guard case .failure(let problem)? = gone else { return XCTFail("gone: \(String(describing: gone))") }
        XCTAssertEqual(problem, .unreachable(server), "«не отвечает» only after the asks again")
        XCTAssertEqual(ScanSupport.sent("GET", "jobs/j1/result"), 1 + ScanJobs.mostMisses)
    }
}
