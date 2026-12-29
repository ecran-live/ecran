import Domain
import Testing

@Suite struct ChartsTests {
    private func series(_ count: Int) -> [Title] {
        (0..<count).map { Title(id: "tt1\($0)", kind: .series, name: "Series \($0)") }
    }

    private func films(_ count: Int) -> [Title] {
        (0..<count).map { Title(id: "tt2\($0)", kind: .film, name: "Film \($0)") }
    }

    @Test func aChartsTitlesOfOneKindAreItsOwnInItsOrder() {
        let chart = ChartTitles(series: series(3), films: films(2))
        #expect(chart.titles(of: .series) == series(3))
        #expect(chart.titles(of: .film) == films(2))
    }

    @Test func ofBothKindsTheyGoByTurnsASeriesFirstAndTheLongerKindsRestFollows() {
        #expect(ChartTitles(series: series(2), films: films(2)).titles(of: nil).map(\.id) == ["tt10", "tt20", "tt11", "tt21"])
        #expect(ChartTitles(series: series(4), films: films(1)).titles(of: nil).map(\.id) == ["tt10", "tt20", "tt11", "tt12", "tt13"])
        #expect(ChartTitles(series: series(1), films: films(3)).titles(of: nil).map(\.id) == ["tt10", "tt20", "tt21", "tt22"])
        #expect(ChartTitles(series: [], films: films(2)).titles(of: nil) == films(2))
        #expect(ChartTitles(series: [], films: []).titles(of: nil).isEmpty)
    }

    @Test func theServicesHaveATileAndARowEachInTheRuledOrderAndThereIsNoOtherList() {
        #expect(Chart.services == [.netflix, .hboMax, .disneyPlus, .primeVideo, .appleTVPlus, .paramountPlus, .skyShowtime])
        #expect(Chart.allCases == Chart.services)
    }

    @Test func aRowOfTheTitlesLikeAnotherIsNoChartsAndIsOfBothKinds() {
        let row = ShelfQuery(like: Title(id: "tt0108778", kind: .series, name: "Friends"))
        #expect(row.isLikeAnother && row.chart == nil && row.kind == nil)
        #expect(row != ShelfQuery(like: Title(id: "tt4154796", kind: .film, name: "Avengers: Endgame")))
        #expect(!ShelfQuery(chart: .netflix).isLikeAnother)
    }

    @Test func aChartsRowIsOfOneKindOrOfBothAndTheCataloguesRowIsNoChart() {
        #expect(ShelfQuery(chart: .netflix).kind == nil && ShelfQuery(chart: .netflix).chart == .netflix)
        #expect(ShelfQuery(chart: .hboMax, kind: .film).kind == .film)
        #expect(ShelfQuery(named: "series-popular", kind: .series, order: .popular).chart == nil)
        #expect(ShelfQuery(chart: .netflix) != ShelfQuery(chart: .netflix, kind: .series))
    }
}
