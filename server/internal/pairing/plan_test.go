package pairing

import (
	"path/filepath"
	"testing"
)

func TestPlanValidation(t *testing.T) {
	for _, cells := range []map[string]string{
		{}, {"512,0,f": "floor"}, {"-0,0,f": "bed0"}, {"0,0,f": "pot4"},
		{"0,0,f": "floor", "2,1,h": "door"},
		{"0,0,f": "bed0", "0,0,h": "door"},
		{"0,0,f": "floor", "0,0,v": "back"},
	} {
		if (Plan{Cells: cells}).Valid() {
			t.Fatalf("accepted invalid plan %v", cells)
		}
	}
}

func TestPlanRevisionAndRestart(t *testing.T) {
	path := filepath.Join(t.TempDir(), "plans.db")
	s, err := OpenService(path)
	if err != nil {
		t.Fatal(err)
	}
	plan := Plan{Cells: map[string]string{"0,0,f": "floor", "0,0,h": "door", "0,0,v": "art"}}
	if !plan.Valid() {
		t.Fatal("valid plan rejected")
	}
	for _, expected := range []bool{true, false} {
		ok, err := s.SavePlan("first", plan)
		if err != nil || ok != expected {
			t.Fatalf("write %v, error %v", ok, err)
		}
	}
	s.Close()
	s, err = OpenService(path)
	if err != nil {
		t.Fatal(err)
	}
	defer s.Close()
	current, err := s.ReadPlan("first", 0)
	if err != nil || current == nil || current.Revision != 1 || current.Cells["0,0,h"] != "door" {
		t.Fatal("lost saved plan")
	}
	if other, err := s.ReadPlan("other", 0); err != nil || other != nil {
		t.Fatal("plan crossed pairs")
	}
	if unchanged, err := s.ReadPlan("first", 1); err != nil || unchanged != nil {
		t.Fatal("resent unchanged plan")
	}
}

func TestOutdoorSections(t *testing.T) {
	p := Plan{Cells: map[string]string{"0,0,f": "floor", "grid": "2", "-7,3,f": "fence1", "0,6,f": "road", "0,9,f": "dock"}}
	if !p.Valid() {
		t.Fatal("valid outdoor plan rejected")
	}
	for key, value := range map[string]string{"dock": "-1", "road5": "off", "fence6": "off", "road0": "unknown", "dock0": "off"} {
		bad := Plan{Cells: map[string]string{"0,0,f": "floor", key: value}}
		if bad.Valid() {
			t.Fatalf("accepted %v", bad.Cells)
		}
	}
}
