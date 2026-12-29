package main

import (
	"cmp"
	"context"
	"fmt"
	"net"
	"slices"
	"strconv"
	"strings"
	"time"

	"google.golang.org/grpc"
)

// Node flags from SakuraFrp API v4 /node/list.
const (
	canCreate    = 1 << 2
	mainland     = 1 << 3
	udp          = 1 << 5
	private      = 1 << 6
	requiresAuth = 1 << 8
	offline      = 1 << 9
	beta         = 1 << 10
)

type room struct {
	port     int32
	userID   int32
	nodes    map[int32]*node
	tunnels  map[int32]*tunnel
	selected int32
	owned    bool
	emit     func(string)
	locate   locator
}

func (r *room) endpoint(t *tunnel) string {
	if t == nil || t.ID <= 0 || t.Status != 0 || !strings.EqualFold(t.Type, "udp") || t.Port != r.port || t.Extra != "" {
		return ""
	}
	if t.IP != "127.0.0.1" && t.IP != "localhost" {
		return ""
	}
	n := r.nodes[t.Node]
	if n == nil || n.Flags&offline != 0 || n.Host == "" {
		return ""
	}
	port, err := strconv.ParseUint(t.Remote, 10, 16)
	if err != nil || port == 0 {
		return ""
	}
	host := strings.Trim(strings.TrimSpace(n.Host), "[]")
	if host == "" || strings.ContainsAny(host, " \t\n\r/\\") {
		return ""
	}
	return net.JoinHostPort(host, t.Remote)
}

func (r *room) match() *tunnel {
	var best *tunnel
	rank := -1
	for _, t := range r.tunnels {
		if r.endpoint(t) == "" || t.State == 3 || t.State == crashed {
			continue
		}
		score := 0
		if t.Name == r.name() {
			score++
		}
		if t.Enabled {
			score += 2
		}
		if t.State == running {
			score += 4
		}
		if score > rank || score == rank && t.ID < best.ID {
			best, rank = t, score
		}
	}
	return best
}

func (r *room) name() string { return fmt.Sprintf("FloorProtocol_%d", r.port) }

func (r *room) freeNodes() []candidate {
	var options []candidate
	for id, n := range r.nodes {
		if id <= 0 || n == nil || n.Host == "" || n.VIP != 0 || n.Flags&(canCreate|udp) != canCreate|udp || n.Flags&(private|requiresAuth|offline|beta) != 0 {
			continue
		}
		options = append(options, candidate{id, n.Name, n.Host})
	}
	// Stable snapshots; ID breaks ties only for equally distant nodes.
	slices.SortFunc(options, func(a, b candidate) int { return cmp.Compare(a.id, b.id) })
	return options
}

type mutate func(int32, *tunnel) (*tunnel, error)

func (r *room) start(ctx context.Context, send mutate, t *tunnel, id int32) string {
	if t == nil {
		r.emit("CREATE")
		var err error
		t, err = send(add, &tunnel{Name: r.name(), Node: id, Type: "udp", IP: "127.0.0.1", Port: r.port})
		if err != nil || r.endpoint(t) == "" || t.Name != r.name() || t.Node != id {
			return "QUOTA"
		}
		r.tunnels[t.ID] = t
		r.owned = t.Enabled
	}
	r.selected = t.ID
	if !t.Enabled && t.State == 0 {
		if ctx.Err() != nil {
			return ""
		}
		if _, err := send(update, &tunnel{ID: t.ID, Enabled: true}); err != nil {
			return "START"
		}
		r.owned = true
	}
	return ""
}

func (r *room) follow(ctx context.Context, states <-chan *state, changes <-chan *change, send mutate) (result string) {
	// Only undo a transition we initiated. An already active launcher tunnel
	// stays active even after a cancel, disconnect, or normal game shutdown.
	defer func() {
		if r.owned && r.selected != 0 {
			if _, err := send(update, &tunnel{ID: r.selected}); err != nil {
				result = "STOP"
			}
		}
	}()
	// Never infer an empty list from a slow RPC. The launcher starts each
	// subscription with a snapshot (including a marker for an empty list).
	const settle = 600 * time.Millisecond
	quiet := time.NewTimer(settle)
	quiet.Stop()
	defer quiet.Stop()
	// A freshly opened launcher may briefly report NoLogin before restoring
	// its own login. Don't ask a signed-in player to click a second time.
	loginGrace := time.NewTimer(4 * time.Second)
	defer loginGrace.Stop()
	loggedOut := false
	ready := false
	var previous string
	var pending <-chan int32
	var snapshot []candidate
	var chosen int32
	for {
		select {
		case <-ctx.Done():
			return ""
		case chosen = <-pending:
			pending = nil
		case s := <-states:
			if s == nil {
				return "SERVICE"
			}
			if u := s.User; u != nil {
				if r.userID != 0 && (u.ID != r.userID || u.Status != loggedIn) {
					r.owned = false
					return "LOGIN"
				}
				loggedOut = u.Status == 1
				if u.Status == loggedIn && u.ID > 0 {
					if r.userID == 0 && ready {
						ready = false
						quiet.Reset(settle)
					}
					r.userID = u.ID
				}
			}
			if s.Nodes != nil {
				r.nodes = s.Nodes.Items
			}
		case c := <-changes:
			if c == nil {
				return "SERVICE"
			}
			if c.Action == clearList {
				clear(r.tunnels)
			} else if t := c.Tunnel; t != nil {
				switch c.Action {
				case add, update:
					r.tunnels[t.ID] = t
				case remove:
					delete(r.tunnels, t.ID)
					if r.selected == t.ID {
						r.owned = false
						return "CLOSED"
					}
				}
			}
			if r.selected == 0 {
				ready = false
				quiet.Reset(settle)
			}
		case <-quiet.C:
			ready = true
		case <-loginGrace.C:
			if loggedOut {
				return "LOGIN"
			}
			if r.userID == 0 {
				loginGrace.Reset(time.Second)
			}
		}
		if r.selected == 0 {
			if !ready || r.userID == 0 || len(r.nodes) == 0 {
				continue
			}
			if ctx.Err() != nil {
				return ""
			}
			t := r.match()
			if t == nil {
				for _, item := range r.tunnels {
					if item.Name == r.name() {
						return "PROFILE"
					}
				}
				if pending != nil {
					continue
				}
				options := r.freeNodes()
				switch len(options) {
				case 0:
					return "NODE"
				case 1:
					chosen = options[0].id
				default:
					// Keep consuming launcher events while locating. Recheck the
					// login, tunnels and eligible nodes before applying a result.
					if !slices.Equal(options, snapshot) {
						snapshot = options
						done := make(chan int32, 1)
						pending = done
						r.emit("LOCATE")
						go func() { done <- nearest(ctx, options, r.locate) }()
						continue
					}
					if chosen == 0 {
						return "LOCATION"
					}
				}
			}
			if code := r.start(ctx, send, t, chosen); code != "" || ctx.Err() != nil {
				return code
			}
		}
		t := r.tunnels[r.selected]
		line := "WAIT"
		if t != nil {
			endpoint := r.endpoint(t)
			if endpoint == "" {
				return "PROFILE"
			}
			if t.State == crashed {
				return "START"
			}
			if t.State == 3 || (!t.Enabled && previous != "" && previous != "WAIT") {
				r.owned = false
				return "CLOSED"
			}
			if t.Enabled && t.State == running {
				if r.owned {
					line = "ONLINE " + endpoint
				} else {
					line = "SHARED " + endpoint
				}
			}
		}
		if line != previous {
			r.emit(line)
			previous = line
		}
	}
}

func serve(ctx context.Context, client *grpc.ClientConn, port int32, emit func(string), locate locator) string {
	ctx, cancel := context.WithCancel(ctx)
	defer cancel()
	r := room{port: port, tunnels: make(map[int32]*tunnel), emit: emit, locate: locate}
	return r.follow(ctx, subscribe[state](ctx, client, "StreamUpdate"), subscribe[change](ctx, client, "StreamTunnels"),
		func(action int32, t *tunnel) (*tunnel, error) { return apply(client, action, t) })
}
