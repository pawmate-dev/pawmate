package pairing

import (
	"regexp"
	"time"
)

// A device records its own outcome only. Pair and role are always derived
// from authentication. IDs survive offline retries and lost HTTP responses.
type Round struct {
	Cursor  int64  `json:"cursor"`
	Nonce   string `json:"nonce"`
	Role    string `json:"role"`
	Day     string `json:"day"`
	Game    string `json:"game"`
	Mode    string `json:"mode"`
	Outcome string `json:"outcome"`
	Millis  int64  `json:"millis"`
}

var gameID = regexp.MustCompile("^[a-z][a-z0-9]{0,30}$")
var roundID = regexp.MustCompile("^[a-f0-9]{32}$")

func (r Round) Valid() bool {
	_, err := time.Parse(time.DateOnly, r.Day)
	if err != nil || !gameID.MatchString(r.Game) || !roundID.MatchString(r.Nonce) || r.Millis < 1 || r.Millis > 86400000 {
		return false
	}
	if r.Mode == "race" {
		return r.Outcome == "win" || r.Outcome == "loss"
	}
	return (r.Mode == "coop" || r.Mode == "solo") && r.Outcome == "complete"
}

func (s *Service) Rounds(pair, role string, after int64, r *Round) ([]Round, error) {
	if r != nil {
		if err := s.db.Exec("INSERT INTO play_rounds(pair_id,role,nonce,day,game,mode,outcome,millis) VALUES(?,?,?,?,?,?,?,?) ON CONFLICT(pair_id,role,nonce) DO NOTHING", pair, role, r.Nonce, r.Day, r.Game, r.Mode, r.Outcome, r.Millis).Error; err != nil {
			return nil, err
		}
	}
	rows := []Round{}
	err := s.db.Raw("SELECT cursor,role,nonce,day,game,mode,outcome,millis FROM play_rounds WHERE pair_id=? AND cursor>? ORDER BY cursor LIMIT 64", pair, after).Scan(&rows).Error
	return rows, err
}
