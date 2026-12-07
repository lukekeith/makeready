//
//  FixtureDeviceMetricsTests.swift
//  MakeReadyCaptureTests
//
//  FixtureDeviceMetrics (ViewRegistry.swift) mirrors CaptureDevice without SnapshotTesting, so the
//  MakeReadyCapture app can compile ViewRegistry.swift. This keeps the two tables in step.
//

import XCTest
import UIKit
@testable import MakeReady

final class FixtureDeviceMetricsTests: XCTestCase {
    func testEveryCaptureDeviceMatchesItsMetrics() {
        for device in CaptureDevice.allCases {
            let metrics = FixtureDeviceMetrics(device.rawValue)
            XCTAssertEqual(metrics.size, device.config.size, device.rawValue)
            XCTAssertEqual(metrics.safeArea, device.config.safeArea, device.rawValue)
        }
    }

    func testMissingOrUnknownKeyReadsAsIphone16ProMax() {
        let expected = CaptureDevice.iphone16ProMax.config
        for key in [nil, "not-a-device"] as [String?] {
            XCTAssertEqual(FixtureDeviceMetrics(key).size, expected.size)
            XCTAssertEqual(FixtureDeviceMetrics(key).safeArea, expected.safeArea)
        }
    }
}
