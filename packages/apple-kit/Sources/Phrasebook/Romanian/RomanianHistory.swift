struct RomanianHistory: HistoryPhrases {
    let device: RomanianDevice

    let history = "Istoric"
    func history(of viewer: String) -> String { "Istoricul lui \(viewer)" }
    let whatWasPlayedAndWhere = "Ce a fost redat, când și pe ce dispozitiv"
    let historyTile = "Istoric, ce a fost redat și pe ce dispozitiv"

    let today = "Azi"
    let yesterday = "Ieri"

    let watched = "Văzut"
    func left(at position: String, of length: String) -> String { "Până la \(position) din \(length)" }

    var onThisDevice: String { "Pe \(device.acest)" }
    func on(_ device: String) -> String { "Pe \(device)" }
    let onADeviceNoLongerPaired = "Pe un dispozitiv care nu mai este asociat"

    let aTitleNotLookedUp = "Un titlu care nu a putut fi căutat"

    let forget = "Uită"
    func forgetPlay(of name: String) -> String { "Uită această redare a titlului \(name)" }
    let forgetAll = "Uită tot"
    let forgetAllQuestion = "Toate redările dispar din acest istoric, pe toate dispozitivele. Locul la care a rămas fiecare film sau episod se păstrează."
    let earlierPlays = "Redări mai vechi"

    let nothingPlayedYet = "Nimic nu a fost redat încă"
    let whatIsListed = "Un film sau un episod redat de pe acest server apare aici, cu dispozitivul pe care a fost redat."
    let couldNotBeRead = "Istoricul nu a putut fi citit de pe server."
    let couldNotBeForgotten = "Serverului nu i s-a putut spune să uite."
    let guestIsBusy = "Serverul nu mai primește schimbări pentru moment. Încearcă din nou în scurt timp."

    func row(_ name: String, _ far: String, _ hour: String, _ device: String) -> String { "\(name), \(far), \(hour), \(device)" }
}
