import SwiftUI
import Testing

@testable import Flick

struct InspectionTests {
    @Test func zoomPanResizeAndFit() {
        let viewport = CGSize(width: 800, height: 600)
        let landscape = CGSize(width: 1600, height: 900)
        let start = InspectionPosition()
        let zoomed = start.adjusted(
            to: 2, around: UnitPoint(x: 0.75, y: 0.5), viewport: viewport, image: landscape)
        #expect(zoomed.offset == CGSize(width: -200, height: 0))
        let panned = zoomed.adjusted(
            to: 2, drag: CGSize(width: 900, height: -900), viewport: viewport, image: landscape)
        #expect(panned.offset == CGSize(width: 400, height: -150))
        let narrow = panned.adjusted(to: 2, viewport: CGSize(width: 200, height: 600), image: landscape)
        #expect(narrow.offset == CGSize(width: 100, height: 0))
        #expect(panned.adjusted(to: 0.1, viewport: viewport, image: landscape) == start)
        #expect(start.adjusted(to: 100, viewport: viewport, image: landscape).scale == 12)
    }
}
