// FloorSakura is a Windows-only child of the local host. One decimal
// argument (the ENet port); stdin closure or a stop byte releases the room.
package main

import (
	"context"
	"fmt"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"time"
	"unsafe"

	"github.com/Microsoft/go-winio"
	"golang.org/x/sys/windows"
	"golang.org/x/sys/windows/registry"
)

const pipeName = "\\\\.\\pipe\\SakuraFrpService3"

func signed(path string) bool {
	if !filepath.IsAbs(path) || strings.HasPrefix(path, "\\\\") {
		return false
	}
	if info, err := os.Stat(path); err != nil || !info.Mode().IsRegular() {
		return false
	}
	name, err := windows.UTF16PtrFromString(path)
	if err != nil {
		return false
	}
	file := windows.WinTrustFileInfo{Size: uint32(unsafe.Sizeof(windows.WinTrustFileInfo{})), FilePath: name}
	trust := windows.WinTrustData{
		Size: uint32(unsafe.Sizeof(windows.WinTrustData{})), UIChoice: windows.WTD_UI_NONE,
		UnionChoice: windows.WTD_CHOICE_FILE, StateAction: windows.WTD_STATEACTION_VERIFY,
		FileOrCatalogOrBlobOrSgnrOrCert: unsafe.Pointer(&file), ProvFlags: windows.WTD_CACHE_ONLY_URL_RETRIEVAL,
	}
	err = windows.WinVerifyTrustEx(windows.InvalidHWND, &windows.WINTRUST_ACTION_GENERIC_VERIFY_V2, &trust)
	trust.StateAction = windows.WTD_STATEACTION_CLOSE
	windows.WinVerifyTrustEx(windows.InvalidHWND, &windows.WINTRUST_ACTION_GENERIC_VERIFY_V2, &trust)
	return err == nil
}

// Consult machine-wide install records, including custom Inno Setup paths.
// Never execute a PATH hit, the game's working directory or an uninstall command.
func installed() string {
	var dirs []string
	for _, name := range []string{"ProgramFiles", "ProgramFiles(x86)"} {
		if path := os.Getenv(name); path != "" {
			dirs = append(dirs, filepath.Join(path, "SakuraFrpLauncher"))
		}
	}
	for _, view := range []uint32{registry.WOW64_64KEY, registry.WOW64_32KEY} {
		root, err := registry.OpenKey(registry.LOCAL_MACHINE, "SOFTWARE\\Microsoft\\Windows\\CurrentVersion\\Uninstall", registry.READ|view)
		if err != nil {
			continue
		}
		names, _ := root.ReadSubKeyNames(-1)
		for _, name := range names {
			key, err := registry.OpenKey(root, name, registry.QUERY_VALUE|view)
			if err != nil {
				continue
			}
			folder, _, _ := key.GetStringValue("InstallLocation")
			key.Close()
			if strings.EqualFold(filepath.Base(filepath.Clean(folder)), "SakuraFrpLauncher") {
				dirs = append(dirs, folder)
			}
		}
		root.Close()
	}
	for _, folder := range dirs {
		exe := filepath.Join(folder, "SakuraLauncher.exe")
		if signed(exe) && signed(filepath.Join(folder, "SakuraFrpService.exe")) {
			return exe
		}
	}
	return ""
}

func isService(pipe net.Conn) bool {
	file, ok := pipe.(interface{ Fd() uintptr })
	var pid uint32
	if !ok || windows.GetNamedPipeServerProcessId(windows.Handle(file.Fd()), &pid) != nil {
		return false
	}
	h, err := windows.OpenProcess(windows.PROCESS_QUERY_LIMITED_INFORMATION, false, pid)
	if err != nil {
		return false
	}
	defer windows.CloseHandle(h)
	path := make([]uint16, 32768)
	n := uint32(len(path))
	if windows.QueryFullProcessImageName(h, 0, &path[0], &n) != nil {
		return false
	}
	exe := windows.UTF16ToString(path[:n])
	return strings.EqualFold(filepath.Base(exe), "SakuraFrpService.exe") && signed(exe)
}

func connect(ctx context.Context, port int32, emit func(string)) string {
	pipe, err := winio.DialPipeContext(ctx, pipeName)
	if err != nil {
		exe := installed()
		if exe == "" {
			return "MISSING"
		}
		if ctx.Err() != nil {
			return ""
		}
		emit("OPEN")
		cmd := exec.Command(exe)
		cmd.Dir = filepath.Dir(exe)
		if cmd.Start() != nil {
			return "SERVICE"
		}
		cmd.Process.Release()
		for i := 0; i < 60 && err != nil; i++ {
			select {
			case <-ctx.Done():
				return ""
			case <-time.After(200 * time.Millisecond):
			}
			pipe, err = winio.DialPipeContext(ctx, pipeName)
		}
		if err != nil {
			return "SERVICE"
		}
	}
	defer pipe.Close()
	if !isService(pipe) {
		return "SERVICE"
	}
	client, err := launcher(pipe)
	if err != nil {
		return "SERVICE"
	}
	defer client.Close()
	return serve(ctx, client, port, emit, locateIP)
}

func main() {
	if len(os.Args) != 2 {
		return
	}
	port, err := strconv.ParseUint(os.Args[1], 10, 16)
	if err != nil || port == 0 {
		return
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go func() { var stop [1]byte; os.Stdin.Read(stop[:]); cancel() }()
	code := connect(ctx, int32(port), func(line string) { fmt.Println(line) })
	if code != "" {
		fmt.Println("ERROR", code)
		// Let Godot drain this final line before Windows closes the pipe.
		if code == "STOP" && ctx.Err() != nil {
			time.Sleep(time.Second)
			return
		}
		select {
		case <-ctx.Done():
		case <-time.After(4 * time.Second):
		}
	}
}
