package pairing

import (
	"strings"
	"time"
	"unicode"
	"unicode/utf8"

	"gorm.io/gorm"
)

// Version is the per-event revision the author edited, not a device clock.
type Countdown struct {
	ID      string `json:"id"`
	Version int64  `json:"version"`
	Event   string `json:"event"`
	Date    string `json:"date"`
	Deleted bool   `json:"deleted"`
}

func (d Countdown) Valid() bool {
	if !roundID.MatchString(d.ID) || d.Version < 0 {
		return false
	}
	if d.Deleted {
		return d.Version > 0 && d.Event == "" && d.Date == ""
	}
	date, err := time.Parse(time.DateOnly, d.Date)
	return err == nil && date.Year() > 0 && strings.TrimSpace(d.Event) != "" &&
		utf8.RuneCountInString(d.Event) <= 80 && strings.IndexFunc(d.Event, unicode.IsControl) < 0
}

type DaySnapshot struct {
	Revision int64        `json:"revision"`
	Conflict bool         `json:"conflict"`
	Events   *[]Countdown `json:"events,omitempty"`
}

// A tombstone retains only identity and version, so a retried insert cannot
// resurrect a deleted event. The snapshot and its revision share one transaction.
func (s *Service) SyncDays(pair string, known int64, change *Countdown) (DaySnapshot, error) {
	var out DaySnapshot
	err := s.db.Transaction(func(tx *gorm.DB) error {
		if change != nil {
			d := *change
			var result *gorm.DB
			if d.Version == 0 {
				result = tx.Exec(`INSERT INTO countdowns(pair_id,id,version,event,date,deleted)
					VALUES(?,?,1,?,?,0) ON CONFLICT(pair_id,id) DO NOTHING`, pair, d.ID, d.Event, d.Date)
			} else {
				result = tx.Exec(`UPDATE countdowns SET version=version+1,event=?,date=?,deleted=?
					WHERE pair_id=? AND id=? AND version=? AND deleted=0`, d.Event, d.Date, d.Deleted, pair, d.ID, d.Version)
			}
			if result.Error != nil {
				return result.Error
			}
			if result.RowsAffected == 0 {
				// A lost response may cause an identical write to be replayed.
				var saved Countdown
				r := tx.Raw("SELECT * FROM countdowns WHERE pair_id=? AND id=?", pair, d.ID).Scan(&saved)
				if r.Error != nil {
					return r.Error
				}
				d.Version++
				out.Conflict = r.RowsAffected == 0 || saved != d
			}
		}
		// Every successful mutation increments exactly one row, including deletes.
		if err := tx.Raw("SELECT COALESCE(SUM(version),0) FROM countdowns WHERE pair_id=?", pair).Scan(&out.Revision).Error; err != nil {
			return err
		}
		if change != nil || known != out.Revision {
			events := []Countdown{}
			if err := tx.Raw("SELECT * FROM countdowns WHERE pair_id=? AND deleted=0 ORDER BY rowid DESC", pair).Scan(&events).Error; err != nil {
				return err
			}
			out.Events = &events
		}
		return nil
	})
	return out, err
}
