package main

import (
	"context"
	"strings"
	"testing"
	"time"
)

func TestNearestCity(t *testing.T) {
	options := []candidate{
		{1, "日本东京都", "jp.example"},
		{4, "#4 广东广州联通", "cn.example"},
		{6, "中国香港", "hk.example"},
		{9, "广州电信", "cn2.example"},
	}
	for _, test := range []struct {
		origin point
		want   int32
	}{
		{point{23.1, 113.3}, 4}, // same city: tie goes to the lower ID
		{point{22.25, 114.2}, 6},
		{point{35.7, 139.7}, 1},
	} {
		id := nearest(t.Context(), options, func(_ context.Context, host string) *point {
			if host != "" {
				t.Errorf("unexpected lookup for known city: %s", host)
			}
			return &test.origin
		})
		if id != test.want {
			t.Errorf("got %d, want %d", id, test.want)
		}
	}
}

func TestNearestUnknownHosts(t *testing.T) {
	options := []candidate{
		{1, "线路 A", "unavailable.example"},
		{2, "", "far.example"},
		{3, "线路 B", "close.example"},
		{4, "线路 C", "close.example"},
	}
	lookup := func(_ context.Context, host string) *point {
		switch host {
		case "":
			return &point{10, 179}
		case "far.example":
			return &point{10, 160}
		case "close.example":
			return &point{10, -179}
		}
		return nil
	}
	if got := nearest(t.Context(), options, lookup); got != 3 {
		t.Errorf("wrong distance across date line: %d", got)
	}
	if nearest(t.Context(), options[:1], lookup) != 0 {
		t.Error("selected a node with unknown location")
	}
}

func TestDecodePoint(t *testing.T) {
	for _, data := range []string{
		"not json",
		`{"success":false,"latitude":30,"longitude":120}`,
		`{"success":true,"latitude":30}`,
		`{"success":true,"latitude":null,"longitude":120}`,
		`{"success":true,"latitude":-91,"longitude":120}`,
		`{"success":true,"latitude":30,"longitude":181}`,
	} {
		if decodePoint(strings.NewReader(data)) != nil {
			t.Errorf("accepted invalid coordinates: %s", data)
		}
	}
	p := decodePoint(strings.NewReader(`{"success":true,"latitude":0,"longitude":-83.4}`))
	if p == nil || *p != (point{0, -83.4}) {
		t.Error("lost valid zero latitude or western longitude")
	}
}

// A login change while a request is pending must prevent a late creation.
func TestLogoutWhileLocating(t *testing.T) {
	ctx, cancel := context.WithTimeout(t.Context(), 3*time.Second)
	defer cancel()
	states := make(chan *state, 2)
	states <- &state{User: &user{ID: 12, Status: loggedIn}, Nodes: &nodes{Items: map[int32]*node{
		1: {Name: "北京", Host: "one.example", Flags: canCreate | udp},
		2: {Name: "广州", Host: "two.example", Flags: canCreate | udp},
	}}}
	changes := make(chan *change, 1)
	changes <- &change{Action: clearList}
	r := room{emit: func(string) {}, locate: func(ctx context.Context, _ string) *point {
		states <- &state{User: &user{Status: 1}}
		<-ctx.Done()
		return nil
	}}
	code := r.follow(ctx, states, changes, func(int32, *tunnel) (*tunnel, error) {
		t.Fatal("modified a tunnel after logout")
		return nil, nil
	})
	if code != "LOGIN" {
		t.Fatalf("got %q, want LOGIN", code)
	}
}
