package httpapi

import (
	"log/slog"
	"net/http"
	"net/url"
	"testing"

	"pawmate/server/internal/config"
	"pawmate/server/internal/pairing"
)

func TestPeriodSync(t *testing.T) {
	service := pairing.NewService()
	defer service.Close()
	router := NewRouter(config.Config{Environment: "test"}, slog.New(slog.NewTextHandler(testLogWriter{}, nil)), service)
	request := func(token, body string, status int) pairing.PeriodSnapshot {
		t.Helper()
		r := performJSONRequest(t, router, http.MethodPost, "/api/v1/periods/sync", body, "Bearer "+token)
		if r.Code != status || r.Header().Get("Cache-Control") != "no-store" {
			t.Fatalf("period response status %d, expected %d without caching", r.Code, status)
		}
		var result pairing.PeriodSnapshot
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
	request(a, `{"change":{"date":"2027-02-29"}}`, http.StatusBadRequest)
	const mark = `{"pair_id":"foreign","change":{"date":"2028-02-29","version":0}}`
	for range 2 {
		result := request(a, mark, http.StatusOK)
		if result.Conflict || result.Revision != 1 {
			t.Fatal("duplicate mark changed revision")
		}
	}
	other, err := service.SyncPeriods("foreign", 0, nil)
	if err != nil || other.Revision != 0 || other.Versions != nil {
		t.Fatal("pair scope leaked")
	}
	result := request(b, "{}", http.StatusOK)
	if result.Versions == nil || (*result.Versions)["2028-02-29"] != 1 {
		t.Fatal("partner did not receive mark")
	}
	if request(b, `{"revision":1}`, http.StatusOK).Versions != nil {
		t.Fatal("unchanged poll transferred dates")
	}
	request(b, `{"change":{"date":"2028-02-29","version":1}}`, http.StatusOK)
	result = request(a, mark, http.StatusOK)
	if !result.Conflict || result.Revision != 2 {
		t.Fatal("stale retry resurrected removed date")
	}
}
