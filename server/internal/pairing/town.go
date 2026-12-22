package pairing

import (
	"fmt"
	"regexp"
)

// A venue can change lot, never its footprint. The fourth row is reserved
// for the entrance. These centres match client/world/town.gd in metres.
var lotCentres = [...]int{-17, 17, -27, 27, -37, 37}
var shopItem = regexp.MustCompile("^town:[0-3]:[023568]$")

func validLots(cells map[string]string, sites string) bool {
	if len(sites) != 4 {
		return false
	}
	var used [6]bool
	for _, slot := range []byte(sites) {
		i := slot - '0'
		if i >= 6 || used[i] {
			return false
		}
		used[i] = true
		left := (lotCentres[i] - 3) / 2
		for x := left; x < left+3; x++ {
			for z := -3; z <= 0; z++ {
				if _, ok := cells[fmt.Sprintf("%d,%d,f", x, z)]; ok {
					return false
				}
			}
		}
	}
	return true
}
