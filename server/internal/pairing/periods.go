package pairing

import (
	"time"

	"gorm.io/gorm"
)

// Each date starts unmarked at version zero. Odd versions are marked,
// even versions are removals. Keeping removals prevents stale retries.
type PeriodChange struct {
	Date    string `json:"date"`
	Version int64  `json:"version"`
}

func (p PeriodChange) Valid() bool {
	date, err := time.Parse(time.DateOnly, p.Date)
	return err == nil && date.Year() > 0 && p.Version >= 0
}

type PeriodSnapshot struct {
	Revision int64             `json:"revision"`
	Versions *map[string]int64 `json:"versions,omitempty"`
	Conflict bool              `json:"conflict"`
}

// Two devices toggling the same visible state request the same next version.
// A replay can never toggle twice, even if another edit has since arrived.
func (s *Service) SyncPeriods(pair string, known int64, change *PeriodChange) (PeriodSnapshot, error) {
	var out PeriodSnapshot
	err := s.db.Transaction(func(tx *gorm.DB) error {
		if change != nil {
			var result *gorm.DB
			if change.Version == 0 {
				result = tx.Exec(`INSERT INTO period_starts(pair_id,date,version) VALUES(?,?,1)
					ON CONFLICT(pair_id,date) DO NOTHING`, pair, change.Date)
			} else {
				result = tx.Exec(`UPDATE period_starts SET version=version+1
					WHERE pair_id=? AND date=? AND version=?`, pair, change.Date, change.Version)
			}
			if result.Error != nil {
				return result.Error
			}
		}
		if err := tx.Raw("SELECT COALESCE(SUM(version),0) FROM period_starts WHERE pair_id=?", pair).Scan(&out.Revision).Error; err != nil {
			return err
		}
		if change == nil && known == out.Revision {
			return nil
		}
		var rows []PeriodChange
		if err := tx.Raw("SELECT date,version FROM period_starts WHERE pair_id=?", pair).Scan(&rows).Error; err != nil {
			return err
		}
		versions := make(map[string]int64, len(rows))
		for _, row := range rows {
			versions[row.Date] = row.Version
		}
		out.Versions = &versions
		out.Conflict = change != nil && versions[change.Date] != change.Version+1
		return nil
	})
	return out, err
}
