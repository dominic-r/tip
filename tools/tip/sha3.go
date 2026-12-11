package main

import (
	"encoding/binary"
	"hash"
	"math/bits"
)

// sqlite.org lists only SHA3-256 hashes, and the standard library has no SHA-3 (golang.org/x/crypto/sha3 is not
// stdlib), so this is FIPS 202 SHA3-256: Keccak-f[1600] in a sponge with rate 136 bytes and the 0x06 domain padding.

const sha3Rate = 136

var keccakRC = [24]uint64{
	0x0000000000000001, 0x0000000000008082, 0x800000000000808a, 0x8000000080008000,
	0x000000000000808b, 0x0000000080000001, 0x8000000080008081, 0x8000000000008009,
	0x000000000000008a, 0x0000000000000088, 0x0000000080008009, 0x000000008000000a,
	0x000000008000808b, 0x800000000000008b, 0x8000000000008089, 0x8000000000008003,
	0x8000000000008002, 0x8000000000000080, 0x000000000000800a, 0x800000008000000a,
	0x8000000080008081, 0x8000000000008080, 0x0000000080000001, 0x8000000080008008,
}

// keccakRot is the rho rotation of lane (x, y), at index x+5y.
var keccakRot = [25]int{0, 1, 62, 28, 27, 36, 44, 6, 55, 20, 3, 10, 43, 25, 39, 41, 45, 15, 21, 8, 18, 2, 61, 56, 14}

func keccakF(a *[25]uint64) {
	for _, rc := range keccakRC {
		var c [5]uint64
		for x := range 5 {
			c[x] = a[x] ^ a[x+5] ^ a[x+10] ^ a[x+15] ^ a[x+20]
		}
		for x := range 5 {
			d := c[(x+4)%5] ^ bits.RotateLeft64(c[(x+1)%5], 1)
			for y := 0; y < 25; y += 5 {
				a[x+y] ^= d
			}
		}
		// rho and pi: lane (x, y) rotates and moves to (y, 2x+3y).
		var b [25]uint64
		for x := range 5 {
			for y := range 5 {
				b[y+5*((2*x+3*y)%5)] = bits.RotateLeft64(a[x+5*y], keccakRot[x+5*y])
			}
		}
		for y := 0; y < 25; y += 5 {
			for x := range 5 {
				a[x+y] = b[x+y] ^ ^b[(x+1)%5+y]&b[(x+2)%5+y]
			}
		}
		a[0] ^= rc
	}
}

type sha3_256 struct {
	a   [25]uint64
	buf []byte
}

func newSHA3_256() hash.Hash { return &sha3_256{} }

func (s *sha3_256) Write(p []byte) (int, error) {
	n := len(p)
	for len(p) > 0 {
		k := min(sha3Rate-len(s.buf), len(p))
		s.buf, p = append(s.buf, p[:k]...), p[k:]
		if len(s.buf) == sha3Rate {
			s.absorb(s.buf)
			s.buf = s.buf[:0]
		}
	}
	return n, nil
}

func (s *sha3_256) absorb(block []byte) {
	for i := range sha3Rate / 8 {
		s.a[i] ^= binary.LittleEndian.Uint64(block[8*i:])
	}
	keccakF(&s.a)
}

func (s *sha3_256) Sum(b []byte) []byte {
	d := *s
	block := make([]byte, sha3Rate)
	copy(block, d.buf)
	block[len(d.buf)] ^= 0x06
	block[sha3Rate-1] ^= 0x80
	d.absorb(block)
	for i := range 4 {
		b = binary.LittleEndian.AppendUint64(b, d.a[i])
	}
	return b
}

func (s *sha3_256) Reset()         { *s = sha3_256{} }
func (s *sha3_256) Size() int      { return 32 }
func (s *sha3_256) BlockSize() int { return sha3Rate }
