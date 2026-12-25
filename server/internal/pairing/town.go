package pairing

import (
	"fmt"
	"regexp"
	"strconv"
	"strings"
)

// A venue can change lot, never its footprint. The fourth row is reserved
// for the entrance. These centres match client/world/town.gd in metres.
var lotCentres = [...]int{-17, 17, -27, 27, -37, 37}
var shopItem = regexp.MustCompile("^town:[0-3]:[023568]$")

// Placements are north-west grid cells. Old four-digit assignments stay
// readable until the first drag. Reject noncanonical or overlong coordinates.
func validLots(cells map[string]string, sites string) bool {
	var corners [4][2]int
	if len(sites) == 4 {
		for i, slot := range []byte(sites) {
			if slot < '0' || slot > '5' {
				return false
			}
			corners[i] = [2]int{(lotCentres[slot-'0'] - 3) / 2, -3}
		}
	} else {
		if len(sites) > 27 {
			return false
		}
		pairs := strings.Split(sites, ";")
		if len(pairs) != 4 {
			return false
		}
		for i, pair := range pairs {
			a, b, ok := strings.Cut(pair, ",")
			x, errX := strconv.Atoi(a)
			z, errZ := strconv.Atoi(b)
			if !ok || errX != nil || errZ != nil || strconv.Itoa(x) != a || strconv.Itoa(z) != b || x < -20 || x > 17 || z < -8 || z > 0 {
				return false
			}
			corners[i] = [2]int{x, z}
		}
	}
	used := map[[2]int]bool{{-1, 3}: true}
	for _, pos := range corners {
		for x := pos[0]; x < pos[0]+3; x++ {
			for z := pos[1]; z < pos[1]+4; z++ {
				key := [2]int{x, z}
				if _, ok := cells[fmt.Sprintf("%d,%d,f", x, z)]; ok || used[key] {
					return false
				}
				used[key] = true
			}
		}
	}
	return true
}
