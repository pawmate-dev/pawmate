package pairing

import (
	"encoding/json"
	"fmt"
	"regexp"
	"strconv"
	"strings"
)

// Plan cells are keyed by x,z,floor/horizontal/vertical, in two-metre units.
type Plan struct {
	Revision int64             `json:"revision"`
	Cells    map[string]string `json:"cells"`
}

var cellPattern = regexp.MustCompile(`^-?[0-3],-?[0-3],[fhv]$`)
var removedSection = regexp.MustCompile(`^(road[0-4]|fence[0-5])$`)
var furnishing = regexp.MustCompile(`^(floor|(bed|pot|sofa|table)[0-3])$`)

// Validate the same finite vocabulary and door clearance as the client.
// No arbitrary model paths, transforms or scripts enter shared state.
func (p Plan) Valid() bool {
	if len(p.Cells) > 132 || p.Revision < 0 {
		return false
	}
	floors, indoor := 0, 0
	for id, kind := range p.Cells {
		// Original sections are implicit. A shorter dock is always connected to shore.
		if (removedSection.MatchString(id) && kind == "off") ||
			(id == "dock" && len(kind) == 1 && kind[0] >= '0' && kind[0] <= '3') {
			continue
		}
		indoor++
		if !cellPattern.MatchString(id) || strings.Contains(id, "-0") {
			return false
		}
		parts := strings.Split(id, ",")
		x, _ := strconv.Atoi(parts[0])
		z, _ := strconv.Atoi(parts[1])
		if parts[2] == "f" {
			if x == 3 || z == 3 || !furnishing.MatchString(kind) {
				return false
			}
			floors++
			continue
		}
		front := p.Cells[fmt.Sprintf("%d,%d,f", x, z)]
		if parts[2] == "v" {
			x--
		} else {
			z--
		}
		back := p.Cells[fmt.Sprintf("%d,%d,f", x, z)]
		if front == "" && back == "" {
			return false
		}
		switch kind {
		case "wall", "window":
		case "art":
			if front == "" {
				return false
			}
		case "back":
			if back == "" {
				return false
			}
		case "door":
			if (front != "" && front != "floor") || (back != "" && back != "floor") {
				return false
			}
		default:
			return false
		}
	}
	return floors > 0 && indoor <= 120
}

// Only deserialize the plan when the caller is behind.
func (s *Service) ReadPlan(pair string, known int64) (*Plan, error) {
	var row struct {
		Revision int64
		Cells    string
	}
	result := s.db.Raw("SELECT revision,cells FROM home_plans WHERE pair_id=? AND revision<>?", pair, known).Scan(&row)
	if result.Error != nil || result.RowsAffected == 0 {
		return nil, result.Error
	}
	p := &Plan{Revision: row.Revision}
	return p, json.Unmarshal([]byte(row.Cells), &p.Cells)
}

// Compare-and-swap in SQLite, including the first simultaneous save.
func (s *Service) SavePlan(pair string, p Plan) (bool, error) {
	raw, err := json.Marshal(p.Cells)
	if err != nil {
		return false, err
	}
	result := s.db.Exec("UPDATE home_plans SET revision=revision+1,cells=? WHERE pair_id=? AND revision=?", string(raw), pair, p.Revision)
	if p.Revision == 0 && result.Error == nil && result.RowsAffected == 0 {
		result = s.db.Exec("INSERT OR IGNORE INTO home_plans (pair_id,revision,cells) VALUES (?,1,?)", pair, string(raw))
	}
	return result.RowsAffected == 1, result.Error
}
