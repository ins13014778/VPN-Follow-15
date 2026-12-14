package main

import (
	"context"
	"crypto/sha1"
	"encoding/json"
	"fmt"
	"os"
	"os/exec"
	"regexp"
	"strings"
	"time"
)

var packs = []string{"cn", "apple-cn", "microsoft@cn", "steam@cn", "category-games-cn", "category-media-cn", "github", "google", "openai", "category-ads-all"}
var hash = regexp.MustCompile("^[a-f0-9]{40}$")

const api = "https://api.github.com/repos/MetaCubeX/meta-rules-dat/"
const builtin = "65820cfb63f4af5b91ab2effc5cdc0213e3a4935"

func verifyRule(data []byte, expected string) bool {
	h := sha1.New()
	fmt.Fprintf(h, "blob %d%c", len(data), 0)
	h.Write(data)
	return fmt.Sprintf("%x", h.Sum(nil)) == expected
}
func syncRules(ref string) {
	var tree struct {
		Tree      []struct{ Path, Sha string }
		Truncated bool
	}
	must(json.Unmarshal(fetch(api+"git/trees/"+ref+":geo/geosite", "8000000"), &tree))
	require(!tree.Truncated)
	ids := map[string]string{}
	for _, b := range tree.Tree {
		ids[b.Path] = b.Sha
	}
	dir, e := os.MkdirTemp(".", "stage-")
	must(e)
	defer os.RemoveAll(dir)
	for _, p := range packs {
		f := p + ".srs"
		expected := ids[f]
		require(hash.MatchString(expected))
		data, e := os.ReadFile("rules/" + f)
		if e != nil || !verifyRule(data, expected) {
			data = fetch("https://raw.githubusercontent.com/MetaCubeX/meta-rules-dat/"+ref+"/geo/geosite/"+f, "8000000")
		}
		require(verifyRule(data, expected))
		must(os.WriteFile(dir+"/"+f, data, 0600))
		ctx, cancel := context.WithTimeout(context.Background(), 8*time.Second)
		err := exec.CommandContext(ctx, "./sing-box", "rule-set", "decompile", dir+"/"+f, "-o", dir+"/test.json").Run()
		cancel()
		must(err)
		must(os.Remove(dir + "/test.json"))
	}
	if ref != builtin {
		dst := "rules-" + ref
		if _, e := os.Stat(dst); os.IsNotExist(e) {
			must(os.Rename(dir, dst))
		}
	}
}
func ruleUpdate(op string) {
	cur, prev := builtin, ""
	if data, e := os.ReadFile("rules.active"); e == nil {
		p := strings.Fields(string(data))
		require(len(p) == 2 && hash.MatchString(p[0]) && hash.MatchString(p[1]))
		cur, prev = p[0], p[1]
	}
	before := cur
	switch op {
	case "info":
	case "sync":
		var b struct{ Commit struct{ Sha string } }
		must(json.Unmarshal(fetch(api+"branches/sing", "1000000"), &b))
		ref := b.Commit.Sha
		require(hash.MatchString(ref))
		syncRules(ref)
		if ref != cur {
			prev, cur = cur, ref
		}
	case "rollback":
		require(prev != "")
		if prev != builtin {
			_, e := os.Stat("rules-" + prev + "/cn.srs")
			must(e)
		}
		cur, prev = prev, cur
	default:
		panic("operation")
	}
	if before != cur {
		must(os.WriteFile("rules.active.tmp", []byte(cur+" "+prev+"\n"), 0600))
		must(os.Rename("rules.active.tmp", "rules.active"))
	}
	must(json.NewEncoder(os.Stdout).Encode(map[string]any{"ref": cur, "previous": prev, "count": len(packs), "changed": before != cur}))
}
