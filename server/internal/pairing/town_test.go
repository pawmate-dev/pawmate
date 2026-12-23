package pairing

import "testing"

func TestTownPlan(t *testing.T) {
	p := Plan{Cells: map[string]string{"0,0,f": "floor", "town": "4123", "town:0:3": "table1", "groceries": "111000"}}
	if !p.Valid() {
		t.Fatal("moved shop with furniture rejected")
	}
	for _, tc := range [][2]string{{"groceries", "000002"}, {"groceries", "11111"}, {"town", "1123"}, {"town", "6123"}, {"town", "102"}, {"town:0:1", "pot0"}, {"town:4:0", "floor"}, {"town:0:6", "door"}, {"town:1:0", "table4"}, {"-19,0,f", "road"}, {"-20,-3,f", "floor"}} {
		p.Cells[tc[0]] = tc[1]
		if p.Valid() {
			t.Errorf("accepted %v", tc)
		}
		delete(p.Cells, tc[0])
		p.Cells["town"] = "4123"
	}
}

func TestDraggedShops(t *testing.T) {
	p := Plan{Cells: map[string]string{"0,0,f": "floor", "town": "-6,-3;4,-8;-10,-3;7,-3"}}
	if !p.Valid() {
		t.Fatal("free placement rejected")
	}
	for _, pos := range []string{"-6,-3;-5,-6;-10,-3;7,-3", "-6,-3;0,-3;-10,-3;7,-3", "-6,-3;4,-9;-10,-3;7,-3", "-6,-3;04,-8;-10,-3;7,-3", "-6,-3;4,-8;-10,-3;18,0", "-6,-3;4,-8;-10,-3"} {
		p.Cells["town"] = pos
		if p.Valid() {
			t.Errorf("accepted %s", pos)
		}
	}
}
