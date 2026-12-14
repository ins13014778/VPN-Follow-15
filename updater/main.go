package main

import (
	"archive/tar"
	"bytes"
	"compress/gzip"
	"context"
	"crypto/sha256"
	"encoding/json"
	"fmt"
	"io"
	"os"
	"os/exec"
	"regexp"
	"strconv"
	"strings"
	"time"
)

var version = regexp.MustCompile("^[0-9]{1,5}[.][0-9]{1,5}[.][0-9]{1,5}$")

func newer(a, b string) bool {
	for i, s := range strings.Split(a, ".") {
		x, _ := strconv.Atoi(s)
		y, _ := strconv.Atoi(strings.Split(b, ".")[i])
		if x != y {
			return x > y
		}
	}
	return false
}
func must(e error) {
	if e != nil {
		panic(e)
	}
}
func require(b bool) {
	if !b {
		panic("invalid")
	}
}
func fetch(url string, limit string) []byte {
	out, e := exec.Command("/system/bin/curl", "-q", "-fsSL", "--proto", "=https", "--proto-redir", "=https", "--max-redirs", "4", "--connect-timeout", "10", "--max-time", "145", "--max-filesize", limit, url).Output()
	must(e)
	return out
}

type release struct {
	Tag               string `json:"tag_name"`
	Draft, Prerelease bool
	Assets            []struct {
		Name, Digest string
		Size         int
	}
}

func latest(core string) (string, string, string, int) {
	repo := "SagerNet/sing-box"
	if core == "mihomo" {
		repo = "MetaCubeX/mihomo"
	}
	var r release
	must(json.Unmarshal(fetch("https://api.github.com/repos/"+repo+"/releases/latest", "4000000"), &r))
	v := strings.TrimPrefix(r.Tag, "v")
	require(version.MatchString(v) && r.Tag == "v"+v && !r.Draft && !r.Prerelease)
	name := "sing-box-" + v + "-android-arm64.tar.gz"
	if core == "mihomo" {
		name = "mihomo-android-arm64-v8-v" + v + ".gz"
	}
	for _, a := range r.Assets {
		if a.Name == name && regexp.MustCompile("^sha256:[0-9a-f]{64}$").MatchString(a.Digest) && a.Size > 0 && a.Size < 96000000 {
			return v, "https://github.com/" + repo + "/releases/download/v" + v + "/" + name, a.Digest, a.Size
		}
	}
	panic("asset")
}
func verify(file, k, v string) {
	arg := "version"
	if k == "mihomo" {
		arg = "-v"
	}
	ctx, cancel := context.WithTimeout(context.Background(), 8*time.Second)
	defer cancel()
	out, e := exec.CommandContext(ctx, file, arg).Output()
	must(e)
	fields := strings.Fields(string(out))
	require(len(fields) > 2 && strings.TrimPrefix(fields[2], "v") == v)
}
func install(k, v, url, digest string, size int) {
	data := fetch(url, "96000000")
	require(len(data) == size && fmt.Sprintf("sha256:%x", sha256.Sum256(data)) == digest)
	gz, e := gzip.NewReader(bytes.NewReader(data))
	must(e)
	defer gz.Close()
	var stream io.Reader = gz
	if k == "sing-box" {
		t := tar.NewReader(gz)
		for {
			h, e := t.Next()
			must(e)
			if h.Name == "sing-box-"+v+"-android-arm64/sing-box" && h.Typeflag == tar.TypeReg {
				stream = t
				break
			}
		}
	}
	f, e := os.CreateTemp("engines", ".stage-")
	must(e)
	defer os.Remove(f.Name())
	defer f.Close()
	n, e := io.Copy(f, io.LimitReader(stream, 200000001))
	must(e)
	require(n > 1000000 && n <= 200000000)
	must(f.Chmod(0700))
	must(f.Sync())
	must(f.Close())
	verify(f.Name(), k, v)
	must(os.Rename(f.Name(), "engines/"+k+"-"+v))
}
func run() {
	require(len(os.Args) == 3)
	op, k := os.Args[1], os.Args[2]
	if k == "rules" {
		ruleUpdate(op)
		return
	}
	base := map[string]string{"sing-box": "1.14.9", "mihomo": "1.19.35"}[k]
	require(base != "")
	must(os.MkdirAll("engines", 0700))
	marker := "engines/" + k + ".active"
	current, old := base, ""
	if data, e := os.ReadFile(marker); e == nil {
		p := strings.Fields(string(data))
		require(len(p) == 2 && version.MatchString(p[0]) && version.MatchString(p[1]))
		current, old = p[0], p[1]
	} else {
		require(os.IsNotExist(e))
	}
	result := map[string]any{"current": current, "previous": old}
	switch op {
	case "info":
	case "check", "install", "verify":
		v, u, d, s := latest(k)
		result["latest"] = v
		result["newer"] = newer(v, current)
		if op == "verify" || op == "install" && newer(v, current) {
			install(k, v, u, d, s)
			if op == "install" {
				old, current = current, v
			}
		}
	case "rollback":
		require(old != "")
		path := "engines/" + k + "-" + old
		if old == base {
			path = "./" + k
		}
		verify(path, k, old)
		current, old = old, current
	default:
		panic("operation")
	}
	if result["current"] != current {
		must(os.WriteFile(marker+".tmp", []byte(current+" "+old+"\n"), 0600))
		must(os.Rename(marker+".tmp", marker))
		result["current"] = current
		result["previous"] = old
		result["changed"] = true
	}
	must(json.NewEncoder(os.Stdout).Encode(result))
}
func main() {
	defer func() {
		if recover() != nil {
			fmt.Fprintln(os.Stderr, "Update failed. Check GitHub availability, release asset and checksum.")
			os.Exit(1)
		}
	}()
	run()
}
