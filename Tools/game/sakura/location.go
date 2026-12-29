package main

import (
	"context"
	"encoding/json"
	"io"
	"math"
	"net"
	"net/http"
	"net/netip"
	"strings"
	"sync"
	"time"
)

type candidate struct {
	id         int32
	name, host string
}

type point struct{ lat, lon float64 }
type locator func(context.Context, string) *point

// The haversine of the central angle orders great-circle distances without
// needing a radius or an inverse trig function. It wraps at the date line.
func (a point) distanceKey(b point) float64 {
	const rad = math.Pi / 180
	x := math.Sin((b.lat - a.lat) * rad / 2)
	y := math.Sin((b.lon - a.lon) * rad / 2)
	return x*x + math.Cos(a.lat*rad)*math.Cos(b.lat*rad)*y*y
}

func cityPoint(name string) *point {
	var best string
	at := len(name)
	for city := range cities {
		i := strings.Index(name, city)
		if i >= 0 && (len(city) > len(best) || len(city) == len(best) && i < at) {
			best, at = city, i
		}
	}
	if best == "" {
		return nil
	}
	p := cities[best]
	return &p
}

func nearest(ctx context.Context, options []candidate, locate locator) int32 {
	ctx, cancel := context.WithTimeout(ctx, 6*time.Second)
	defer cancel()
	origin := locate(ctx, "")
	if origin == nil {
		return 0
	}

	// Prefer the launcher's city label to the registered location of an ISP.
	// Resolve each remaining host at most once, with a shared time budget.
	positions := make([]*point, len(options))
	unknown := make(map[string][]int)
	for i, n := range options {
		positions[i] = cityPoint(n.name)
		if positions[i] == nil {
			unknown[n.host] = append(unknown[n.host], i)
		}
	}
	jobs := make(chan string, len(unknown))
	for host := range unknown {
		jobs <- host
	}
	close(jobs)
	var wg sync.WaitGroup
	for range min(4, len(unknown)) {
		wg.Go(func() {
			for host := range jobs {
				if ctx.Err() != nil {
					return
				}
				p := locate(ctx, host)
				for _, i := range unknown[host] {
					positions[i] = p
				}
			}
		})
	}
	wg.Wait()
	var id int32
	best := math.Inf(1)
	for i, p := range positions {
		if p != nil {
			if d := origin.distanceKey(*p); d < best {
				best, id = d, options[i].id
			}
		}
	}
	return id
}

// Use the host's own egress, not a proxy configured for HTTP tools. Only
// the fixed geolocation service receives requests, never a node-supplied URL.
var geoClient = &http.Client{
	Transport:     &http.Transport{IdleConnTimeout: 10 * time.Second},
	CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse },
}

func locateIP(ctx context.Context, host string) *point {
	ip := "" // Omit the address to locate the requester without fetching its IP.
	if host != "" {
		addrs, err := net.DefaultResolver.LookupNetIP(ctx, "ip", strings.Trim(host, "[]"))
		if err != nil {
			return nil
		}
		for _, addr := range addrs {
			addr = addr.Unmap()
			if addr.IsGlobalUnicast() && !addr.IsPrivate() && addr.Zone() == "" && !sharedNetwork.Contains(addr) {
				ip = addr.String()
				break
			}
		}
		if ip == "" {
			return nil
		}
	}
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, "https://ipwho.is/"+ip+"?fields=success,latitude,longitude", nil)
	if err != nil {
		return nil
	}
	resp, err := geoClient.Do(req)
	if err != nil {
		return nil
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return nil
	}
	return decodePoint(resp.Body)
}

var sharedNetwork = netip.MustParsePrefix("100.64.0.0/10")

func decodePoint(body io.Reader) *point {
	var data struct {
		Success             bool
		Latitude, Longitude *float64
	}
	if err := json.NewDecoder(io.LimitReader(body, 4096)).Decode(&data); err != nil || !data.Success ||
		data.Latitude == nil || data.Longitude == nil || math.Abs(*data.Latitude) > 90 || math.Abs(*data.Longitude) > 180 {
		return nil
	}
	return &point{*data.Latitude, *data.Longitude}
}
