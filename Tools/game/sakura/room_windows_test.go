package main

import (
	"context"
	"fmt"
	"os"
	"slices"
	"testing"
	"time"

	"github.com/Microsoft/go-winio"
	"google.golang.org/grpc"
	"google.golang.org/protobuf/types/known/emptypb"
)

func TestChoice(t *testing.T) {
	r := room{port: 24572, nodes: map[int32]*node{
		1: {Flags: canCreate | udp, VIP: 1, Host: "paid.example"},
		2: {Flags: canCreate | udp | offline, Host: "offline.example"},
		3: {Flags: canCreate, Host: "tcp.example"},
		4: {Flags: canCreate | udp, Host: "room.example"},
		5: {Flags: canCreate | udp | requiresAuth, Host: "auth.example"},
		6: {Flags: canCreate | udp | private, Host: "private.example"},
		7: {Flags: canCreate | udp | beta, Host: "beta.example"},
		8: {Flags: udp, Host: "full.example"},
	}, tunnels: map[int32]*tunnel{}}
	if got := r.freeNodes(); len(got) != 1 || got[0].id != 4 {
		t.Fatal("must select a free UDP node")
	}
	base := tunnel{ID: 8, Node: 4, Type: "udp", IP: "127.0.0.1", Port: 24572, Remote: "33301"}
	for _, edit := range []func(*tunnel){
		func(x *tunnel) { x.IP = "192.168.0.5" }, func(x *tunnel) { x.Port++ },
		func(x *tunnel) { x.Type = "tcp" }, func(x *tunnel) { x.Remote = "65536" },
		func(x *tunnel) { x.Remote = "0" }, func(x *tunnel) { x.Extra = "plugin = custom" },
		func(x *tunnel) { x.Status = 2 }, func(x *tunnel) { x.Node = 2 },
	} {
		x := base
		edit(&x)
		if r.endpoint(&x) != "" {
			t.Fatal("unsafe mapping")
		}
	}
	live := base
	live.ID = 9
	live.Enabled = true
	live.State = running
	r.tunnels[base.ID] = &base
	r.tunnels[live.ID] = &live
	if r.match() != &live {
		t.Fatal("prefer live tunnel")
	}
}

// Run the real gRPC client and its protobuf codecs on a private pipe. The
// fixture never calls discovery, starts a launcher or opens an IP socket.
func TestRoomPipe(t *testing.T) {
	for _, mode := range []string{"create", "single", "unlocated", "shared", "enable", "logged-out"} {
		t.Run(mode, func(t *testing.T) {
			ctx, cancel := context.WithTimeout(context.Background(), 6*time.Second)
			defer cancel()
			path := fmt.Sprintf("\\\\.\\pipe\\FloorRoomTest-%d", os.Getpid())
			listener, err := winio.ListenPipe(path, nil)
			if err != nil {
				t.Fatal(err)
			}
			defer listener.Close()
			srv := grpc.NewServer()
			defer srv.Stop()
			changes := make(chan *change, 8)
			calls := make(chan string, 8)
			initial := &tunnel{ID: 91, Node: 9, Name: "FloorProtocol_24572", Type: "udp", IP: "127.0.0.1", Port: 24572, Remote: "33301"}
			if mode == "shared" {
				initial.Enabled = true
				initial.State = running
			}
			changes <- &change{Action: clearList}
			if mode == "shared" || mode == "enable" {
				changes <- &change{Action: add, Tunnel: initial}
			}
			srv.RegisterService(&grpc.ServiceDesc{
				ServiceName: "NatfrpService", HandlerType: (*interface{})(nil),
				Streams: []grpc.StreamDesc{
					{StreamName: "StreamUpdate", ServerStreams: true, Handler: func(_ any, s grpc.ServerStream) error {
						if err := s.RecvMsg(&emptypb.Empty{}); err != nil {
							return err
						}
						u := &user{ID: 63, Status: loggedIn}
						if mode == "logged-out" {
							u = &user{Status: 1}
						}
						items := map[int32]*node{
							9: {Name: "四川成都电信", Flags: canCreate | udp | mainland, Host: "edge.example"},
						}
						if mode != "single" {
							items[1] = &node{Name: "日本东京", Flags: canCreate | udp, Host: "far.example"}
						}
						if err := s.SendMsg(&state{User: u, Nodes: &nodes{Items: items}}); err != nil {
							return err
						}
						<-s.Context().Done()
						return nil
					}},
					{StreamName: "StreamTunnels", ServerStreams: true, Handler: func(_ any, s grpc.ServerStream) error {
						if err := s.RecvMsg(&emptypb.Empty{}); err != nil {
							return err
						}
						for {
							select {
							case <-s.Context().Done():
								return nil
							case c := <-changes:
								if err := s.SendMsg(c); err != nil {
									return err
								}
							}
						}
					}},
				},
				Methods: []grpc.MethodDesc{{MethodName: "UpdateTunnel", Handler: func(_ any, _ context.Context, decode func(any) error, _ grpc.UnaryServerInterceptor) (any, error) {
					var req change
					if err := decode(&req); err != nil {
						return nil, err
					}
					x := req.Tunnel
					if req.Action == add && x.Node == 9 && x.Port == 24572 && x.IP == "127.0.0.1" && x.Type == "udp" && x.Remote == "" && x.Name == initial.Name {
						calls <- "create"
						return &change{Action: add, Tunnel: initial}, nil
					}
					if req.Action != update || x.ID != 91 {
						return nil, fmt.Errorf("unexpected request")
					}
					if x.Enabled {
						calls <- "start"
						up := *initial
						up.Enabled = true
						up.State = running
						changes <- &change{Action: update, Tunnel: &up}
					} else {
						calls <- "stop"
					}
					return &change{}, nil
				}}},
			}, nil)
			go srv.Serve(listener)
			pipe, err := winio.DialPipeContext(ctx, path)
			if err != nil {
				t.Fatal(err)
			}
			defer pipe.Close()
			if isService(pipe) {
				t.Fatal("production must not trust a mock service")
			}
			client, err := launcher(pipe)
			if err != nil {
				t.Fatal(err)
			}
			defer client.Close()
			var lines []string
			code := serve(ctx, client, 24572, func(line string) {
				lines = append(lines, line)
				if line == "ONLINE edge.example:33301" || line == "SHARED edge.example:33301" {
					cancel()
				}
			}, func(_ context.Context, host string) *point {
				if host != "" || mode != "create" && mode != "unlocated" {
					t.Errorf("unexpected geolocation request in %s: %q", mode, host)
				}
				if mode == "unlocated" {
					return nil
				}
				return &point{30.66, 104.07}
			})
			if mode == "unlocated" {
				if code != "LOCATION" || len(calls) > 0 || !slices.Equal(lines, []string{"LOCATE"}) {
					t.Fatalf("unexpected creation without location: %s, %v", code, lines)
				}
				return
			}
			if mode == "logged-out" {
				if code != "LOGIN" || len(calls) > 0 {
					t.Fatalf("logged-out: %s", code)
				}
				return
			}
			if code != "" || ctx.Err() != context.Canceled {
				t.Fatalf("code=%s, events=%v", code, lines)
			}
			if mode == "shared" {
				if len(calls) > 0 || !slices.Equal(lines, []string{"SHARED edge.example:33301"}) {
					t.Fatal("modified borrowed tunnel")
				}
				return
			}
			var got []string
			for len(calls) > 0 {
				got = append(got, <-calls)
			}
			want := []string{"start", "stop"}
			if mode == "create" || mode == "single" {
				want = append([]string{"create"}, want...)
			}
			if !slices.Equal(got, want) || !slices.Contains(lines, "WAIT") || slices.Contains(lines, "LOCATE") != (mode == "create") {
				t.Fatalf("calls=%v, events=%v", got, lines)
			}
		})
	}
}
