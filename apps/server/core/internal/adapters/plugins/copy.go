package plugins

import (
	"fmt"

	"ecran.live/server/internal/contract"
	"ecran.live/server/internal/domain"
)

// What a plugin answered, copied member by member into the server's own
// types. The rules, the same for every kind:
//
//   - Words that are drawn (a label, a name) are cut at their length.
//   - What names something (an id, a path, a kind, a file) is taken as it
//     is or not at all.
//   - An item with anything in its text that is not drawn (a line's end, a
//     control character) is left out, and so is one whose ids or path are
//     not what they should be.
//   - What is beyond the most of a kind is left out.
//   - A member the server did not ask for is not copied, so it goes nowhere.

func titleOf(asked domain.Asked) contract.Title {
	title := contract.Title{Kind: string(asked.Kind), IDs: contract.IDs{IMDb: asked.IMDb}}
	if asked.Kind == domain.Series {
		season, episode := asked.Season, asked.Episode
		title.Season, title.Episode = &season, &episode
	}
	return title
}

func deviceOf(asker domain.Asker) contract.PluginDevice {
	return contract.PluginDevice{Mark: asker.Mark, Address: asker.Address, Player: asker.Player}
}

func copyAbout(given contract.PluginAbout) (domain.About, error) {
	name, ok := domain.ReadLine(given.Name, domain.AboutNameMost)
	if !ok {
		return domain.About{}, fmt.Errorf("%w: its name is not one line of text", domain.ErrPluginWrong)
	}
	about := domain.About{Name: name}
	if given.Version != "" {
		about.Version, _ = domain.ReadLine(given.Version, domain.AboutVersionMost)
	}
	for _, named := range given.Kinds {
		if kind, known := domain.ReadKind(named); known && !contains(about.Kinds, kind) {
			about.Kinds = append(about.Kinds, kind)
		}
	}
	return about, nil
}

func contains[T comparable](list []T, item T) bool {
	for _, each := range list {
		if each == item {
			return true
		}
	}
	return false
}

func copyOffers(given []contract.PluginVersion) []domain.Offer {
	var offers []domain.Offer
	for _, version := range given {
		if len(offers) == domain.MaxVersions {
			break
		}
		if offer, ok := copyOffer(version); ok {
			offers = append(offers, offer)
		}
	}
	return offers
}

func copyOffer(given contract.PluginVersion) (domain.Offer, bool) {
	var offer domain.Offer
	var ok bool
	if offer.Path, ok = domain.ReadPath(given.Path); !ok {
		return domain.Offer{}, false
	}
	if offer.Label, ok = domain.ReadLine(given.Label, domain.LabelMost); !ok {
		return domain.Offer{}, false
	}
	if given.Source != "" {
		if offer.Source, ok = domain.ReadLine(given.Source, domain.SourceMost); !ok {
			return domain.Offer{}, false
		}
	}
	if given.File != nil {
		if given.File.Name != "" {
			if offer.FileName, ok = domain.ReadName(given.File.Name, domain.FileNameMost); !ok {
				return domain.Offer{}, false
			}
		}
		if given.File.Bytes != 0 {
			if !domain.ReadFileBytes(given.File.Bytes) {
				return domain.Offer{}, false
			}
			offer.FileBytes = given.File.Bytes
		}
	}
	if given.Video != nil {
		if given.Video.Height != 0 {
			if !domain.ReadHeight(given.Video.Height) {
				return domain.Offer{}, false
			}
			offer.Height = given.Video.Height
		}
		if given.Video.HDR != "" {
			if offer.HDR, ok = domain.ReadHDR(given.Video.HDR); !ok {
				return domain.Offer{}, false
			}
		}
	}
	if len(given.Audio) > domain.MaxAudio {
		return domain.Offer{}, false
	}
	for _, tag := range given.Audio {
		language, ok := domain.ReadLanguage(tag)
		if !ok {
			return domain.Offer{}, false
		}
		if !contains(offer.Audio, language) {
			offer.Audio = append(offer.Audio, language)
		}
	}
	offer.Dubbed = given.Dubbed
	if given.Holders != nil {
		if !domain.ReadHolders(*given.Holders) {
			return domain.Offer{}, false
		}
		holders := *given.Holders
		offer.Holders = &holders
	}
	return offer, true
}

func copySkip(given contract.Skip) domain.Skip {
	var skip domain.Skip
	for _, part := range given.Parts {
		if copied, ok := copyPart(part); ok && !hasPart(skip.Parts, copied.Kind) {
			skip.Parts = append(skip.Parts, copied)
		}
	}
	for _, named := range given.Pending {
		if kind, ok := domain.ReadPartKind(named); ok && !contains(skip.Pending, kind) && !hasPart(skip.Parts, kind) {
			skip.Pending = append(skip.Pending, kind)
		}
	}
	return skip
}

func hasPart(parts []domain.Part, kind domain.PartKind) bool {
	for _, part := range parts {
		if part.Kind == kind {
			return true
		}
	}
	return false
}

func copyPart(given contract.Part) (domain.Part, bool) {
	kind, ok := domain.ReadPartKind(given.Kind)
	if !ok || !domain.ReadSeconds(given.Start) {
		return domain.Part{}, false
	}
	part := domain.Part{Kind: kind, Start: given.Start, Own: given.Own}
	if given.End != nil {
		if !domain.ReadSeconds(*given.End) || *given.End <= given.Start {
			return domain.Part{}, false
		}
		end := *given.End
		part.End = &end
	} else if kind != domain.Credits {
		// An intro and a recap end before the file does.
		return domain.Part{}, false
	}
	if given.Agreed != nil {
		if *given.Agreed < 0 || *given.Agreed > domain.MaxAgreed {
			return domain.Part{}, false
		}
		agreed := *given.Agreed
		part.Agreed = &agreed
	}
	if given.Over != "" {
		if kind != domain.Credits {
			return domain.Part{}, false
		}
		if part.Over, ok = domain.ReadOver(given.Over); !ok {
			return domain.Part{}, false
		}
	}
	return part, true
}

func copyRows(given []contract.Row) []domain.Row { return copyRowsNoting(given, nil) }

// copyRowsNoting copies rows as copyRows does, and notes in left what it
// left out and why, where somebody is told (a file plugin's owner).
func copyRowsNoting(given []contract.Row, left *domain.Left) []domain.Row {
	var rows []domain.Row
	for at, row := range given {
		if len(rows) == domain.MaxRows {
			left.Many(domain.LeftRowsPastMost, 0, len(given)-at)
			break
		}
		copied, why := copyRow(row, at+1, left)
		switch {
		case why != 0:
			left.Out(why, at+1)
		case hasRow(rows, copied.ID):
			left.Out(domain.LeftRowTwice, at+1)
		default:
			rows = append(rows, copied)
		}
	}
	return rows
}

func hasRow(rows []domain.Row, id string) bool {
	for _, row := range rows {
		if row.ID == id {
			return true
		}
	}
	return false
}

// copyRow copies one row, the number-th of its answer, or says why it is
// left out. The titles it leaves out are noted in left.
func copyRow(given contract.Row, number int, left *domain.Left) (domain.Row, domain.LeftWhy) {
	var row domain.Row
	var ok bool
	if row.ID, ok = domain.ReadRowID(given.ID); !ok {
		return domain.Row{}, domain.LeftRowID
	}
	if row.Name, ok = domain.ReadLine(given.Name, domain.RowNameMost); !ok {
		return domain.Row{}, domain.LeftRowName
	}
	for at, title := range given.Titles {
		if len(row.Titles) == domain.MaxRowTitles {
			left.Many(domain.LeftTitlesPastMost, number, len(given.Titles)-at)
			break
		}
		if copied, why := copyRowTitle(title); why != 0 {
			left.Out(why, number)
		} else {
			row.Titles = append(row.Titles, copied)
		}
	}
	return row, 0
}

// copyRowTitle copies one title of a row, or says why it is left out.
func copyRowTitle(given contract.RowTitle) (domain.RowTitle, domain.LeftWhy) {
	title, err := domain.ReadTitle(given.Kind, given.IDs.IMDb)
	if err != nil {
		if _, err := domain.ReadTitle(string(domain.Movie), given.IDs.IMDb); err != nil {
			return domain.RowTitle{}, domain.LeftTitleIMDb
		}
		return domain.RowTitle{}, domain.LeftTitleKind
	}
	copied := domain.RowTitle{Title: title}
	if given.Name != "" {
		var ok bool
		if copied.Name, ok = domain.ReadLine(given.Name, domain.TitleNameMost); !ok {
			return domain.RowTitle{}, domain.LeftTitleName
		}
	}
	if given.Year != 0 {
		if !domain.ReadYear(given.Year) {
			return domain.RowTitle{}, domain.LeftTitleYear
		}
		copied.Year = given.Year
	}
	if given.Here != nil {
		here := *given.Here
		copied.Here = &here
	}
	return copied, 0
}
