package main

import "testing"

func TestVersions(t *testing.T) {
	if !newer("1.10.0", "1.9.9") || newer("1.1.1", "1.1.2") || newer("1.0.0", "1.0.0") {
		t.Fatal("ordering")
	}
	for _, s := range []string{"1.0.0-rc1", "../bin", "1.0.0;id", "1.2"} {
		if version.MatchString(s) {
			t.Fatal(s)
		}
	}
}
