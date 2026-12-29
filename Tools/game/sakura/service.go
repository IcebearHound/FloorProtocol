// SakuraFrp Launcher 3 / NatfrpService. Only use the local session. No login,
// remote management, log capture or configuration access. These are the
// protobuf fields needed from the launcher's StreamUpdate / StreamTunnels
// and UpdateTunnel contracts (https://launcher.natfrp.com/). grpc-go accepts
// the MessageV1 interface; deliberately omit unrelated fields from the model.
package main

import (
	"context"
	"net"
	"sync/atomic"
	"time"

	"google.golang.org/grpc"
	"google.golang.org/grpc/credentials/insecure"
	"google.golang.org/protobuf/types/known/emptypb"
)

type message struct{}

func (*message) ProtoMessage()  {}
func (*message) String() string { return "launcher" }
func (*message) Reset()         {} // each receive uses a new, zero-valued message

type state struct {
	message
	User  *user  `protobuf:"bytes,1,opt,name=user"`
	Nodes *nodes `protobuf:"bytes,2,opt,name=nodes"`
}
type user struct {
	message
	Status int32 `protobuf:"varint,1,opt,name=status"`
	ID     int32 `protobuf:"varint,2,opt,name=id"`
}
type nodes struct {
	message
	Items map[int32]*node `protobuf:"bytes,1,rep,name=nodes" protobuf_key:"varint,1,opt,name=key" protobuf_val:"bytes,2,opt,name=value"`
}
type node struct {
	message
	Name  string `protobuf:"bytes,2,opt,name=name"`
	Flags int32  `protobuf:"varint,3,opt,name=flag"`
	Host  string `protobuf:"bytes,4,opt,name=host"`
	VIP   int32  `protobuf:"varint,6,opt,name=vip"`
}
type change struct {
	message
	Action int32   `protobuf:"varint,1,opt,name=action"`
	Tunnel *tunnel `protobuf:"bytes,2,opt,name=tunnel"`
}
type tunnel struct {
	message
	ID      int32  `protobuf:"varint,1,opt,name=id"`
	Node    int32  `protobuf:"varint,2,opt,name=node"`
	Name    string `protobuf:"bytes,3,opt,name=name"`
	Type    string `protobuf:"bytes,4,opt,name=type"`
	Extra   string `protobuf:"bytes,6,opt,name=extra"`
	Status  int32  `protobuf:"varint,7,opt,name=status"`
	Enabled bool   `protobuf:"varint,8,opt,name=enabled"`
	State   int32  `protobuf:"varint,9,opt,name=state"`
	IP      string `protobuf:"bytes,10,opt,name=local_ip"`
	Port    int32  `protobuf:"varint,11,opt,name=local_port"`
	Remote  string `protobuf:"bytes,12,opt,name=remote"`
}

const (
	add       = 1
	update    = 2
	remove    = 3
	clearList = 4
	loggedIn  = 3
	running   = 2
	crashed   = 4
)

// Bind the entire session to one local pipe. Never replay an operation on a
// restarted launcher or a different login. No TCP listener, DNS or Web UI.
func launcher(pipe net.Conn) (*grpc.ClientConn, error) {
	var used atomic.Bool
	return grpc.NewClient("passthrough:///localhost", grpc.WithTransportCredentials(insecure.NewCredentials()),
		grpc.WithDisableRetry(), grpc.WithContextDialer(func(context.Context, string) (net.Conn, error) {
			if used.Swap(true) {
				return nil, net.ErrClosed
			}
			return pipe, nil
		}))
}

func subscribe[T any](ctx context.Context, client *grpc.ClientConn, method string) <-chan *T {
	events := make(chan *T)
	go func() {
		defer close(events)
		stream, err := client.NewStream(ctx, &grpc.StreamDesc{ServerStreams: true}, "/NatfrpService/"+method)
		if err != nil || stream.SendMsg(&emptypb.Empty{}) != nil || stream.CloseSend() != nil {
			return
		}
		for {
			event := new(T)
			if stream.RecvMsg(event) != nil {
				return
			}
			select {
			case events <- event:
			case <-ctx.Done():
				return
			}
		}
	}()
	return events
}

func apply(client *grpc.ClientConn, action int32, t *tunnel) (*tunnel, error) {
	// Resolve an in-flight start even if the room closes, so it can be paired
	// with a stop. The caller never blocks Godot's frame loop.
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	var result change
	err := client.Invoke(ctx, "/NatfrpService/UpdateTunnel", &change{Action: action, Tunnel: t}, &result)
	return result.Tunnel, err
}
