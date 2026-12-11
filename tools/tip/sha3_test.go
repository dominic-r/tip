package main

import (
	"encoding/hex"
	"strings"
	"testing"
)

// The SHA3-256 example values NIST publishes for FIPS 202.
func TestSHA3_256(t *testing.T) {
	for _, tc := range []struct {
		name, msg, want string
	}{
		{"empty", "", "a7ffc6f8bf1ed76651c14756a061d662f580ff4de43b49fa82d80a4b80f8434a"},
		{"abc", "abc", "3a985da74fe225b2045c172d6bd390bd855f086e3e9d525b46bfe24511431532"},
		{"448 bits", "abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq",
			"41c0dba2a9d6240849100376a8235e2c82e1b9998a999e21db32dd97496d3376"},
		{"896 bits", "abcdefghbcdefghicdefghijdefghijkefghijklfghijklmghijklmnhijklmnoijklmnopjklmnopqklmnopqrlmnopqrsmnopqrstnopqrstu",
			"916f6061fe879741ca6469b43971dfdb28b1a32dc36cb3254e812be27aad1d18"},
		{"1600 bits of 0xa3", strings.Repeat("\xa3", 200), "79f38adec5c20307a98ef76e8324afbfd46cfd81b22e3973c65fa1bd9de31787"},
		{"a million a", strings.Repeat("a", 1_000_000), "5c8875ae474a3634ba4fd55ec85bffd661f32aca75c6d699d0cdcb6c115891c1"},
	} {
		t.Run(tc.name, func(t *testing.T) {
			// Write in uneven pieces, so input crosses block boundaries mid-write.
			h := newSHA3_256()
			for msg := tc.msg; msg != ""; {
				n := min(len(msg), 97)
				h.Write([]byte(msg[:n]))
				msg = msg[n:]
			}
			if got := hex.EncodeToString(h.Sum(nil)); got != tc.want {
				t.Errorf("SHA3-256 = %s, want %s", got, tc.want)
			}
		})
	}
}
