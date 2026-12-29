/// How Romanian puts a number before a noun: "1 film", "2 filme",
/// "19 filme", "20 de filme", "100 de filme", "101 filme". From 20 on
/// the noun takes "de", except where the last two digits are 01 to 19.
enum RomanianCount {
    static func of(_ number: Int, one: String, many: String) -> String {
        if number == 1 { return "1 \(one)" }
        let tail = abs(number) % 100
        let takesDe = number != 0 && (tail == 0 || tail >= 20)
        return takesDe ? "\(number) de \(many)" : "\(number) \(many)"
    }
}
