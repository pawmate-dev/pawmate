package httpapi

import (
	"log/slog"
	"net/http"
	"net/url"
	"testing"

	"pawmate/server/internal/config"
	"pawmate/server/internal/pairing"
)

func TestCountdownSync(t *testing.T) {
	service := pairing.NewService()
	defer service.Close()
	router := NewRouter(config.Config{Environment: "test"}, slog.New(slog.NewTextHandler(testLogWriter{}, nil)), service)
	const path = "/api/v1/countdowns/sync"
	request := func(token, body string, status int) pairing.DaySnapshot {
		t.Helper()
		r := performJSONRequest(t, router, http.MethodPost, path, body, "Bearer "+token)
		if r.Code != status || r.Header().Get("Cache-Control") != "no-store" {
			t.Fatalf("countdown response status %d, expected %d without caching", r.Code, status)
		}
		var result pairing.DaySnapshot
		if status == http.StatusOK {
			decodeJSON(t, r, &result)
		}
		return result
	}
	request("invalid", "{}", http.StatusUnauthorized)
	invite, err := service.CreateInvite("https://home.example.test")
	if err != nil {
		t.Fatal(err)
	}
	link, _ := url.Parse(invite.URL)
	partner, err := service.RedeemInvite(link.Query().Get("code"))
	if err != nil {
		t.Fatal(err)
	}
	a, b := invite.InviterToken, partner.InviteeToken
	const start = `{"pair_id":"foreign","change":{"id":"0123456789abcdef0123456789abcdef",`
	request(a, start+`"event":" ","date":"2028-02-29"}}`, http.StatusBadRequest)
	request(a, start+`"event":"Trip","date":"2027-02-29"}}`, http.StatusBadRequest)
	create := start + `"event":"Trip","date":"2028-02-29"}}`
	for range 2 {
		result := request(a, create, http.StatusOK)
		if result.Conflict || result.Revision != 1 {
			t.Fatal("replayed insert changed revision")
		}
	}
	other, err := service.SyncDays("foreign", 0, nil)
	if err != nil || other.Revision != 0 || other.Events != nil {
		t.Fatal("pair scope leaked")
	}
	result := request(b, "{}", http.StatusOK)
	if result.Events == nil || len(*result.Events) != 1 || (*result.Events)[0].Event != "Trip" {
		t.Fatal("partner did not receive event")
	}
	if request(b, `{"revision":1}`, http.StatusOK).Events != nil {
		t.Fatal("unchanged poll transferred events")
	}
	edit := start + `"version":1,"event":"Holiday","date":"2028-03-01"}}`
	if request(b, edit, http.StatusOK).Revision != 2 {
		t.Fatal("partner edit failed")
	}
	if !request(a, start+`"version":1,"deleted":true}}`, http.StatusOK).Conflict {
		t.Fatal("stale delete accepted")
	}
	request(a, start+`"version":2,"deleted":true}}`, http.StatusOK)
	result = request(b, `{"revision":2}`, http.StatusOK)
	if result.Events == nil || len(*result.Events) != 0 || result.Revision != 3 {
		t.Fatal("last deletion did not clear partner cache")
	}
	if !request(a, create, http.StatusOK).Conflict {
		t.Fatal("stale create resurrected deleted event")
	}
}
