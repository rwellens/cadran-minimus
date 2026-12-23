// Slices a 3x2 icon sheet into six PNGs, dropping the soft halo (low alpha) and trimming to content.
package main

import (
	"fmt"
	"image"
	"image/color"
	"image/png"
	"os"
	"path/filepath"
)

func main() {
	src, out := os.Args[1], os.Args[2]
	f, err := os.Open(src)
	if err != nil {
		panic(err)
	}
	img, err := png.Decode(f)
	if err != nil {
		panic(err)
	}
	names := []string{"heart", "sunrise", "sunset", "floors", "steps", "recovery"}
	b := img.Bounds()
	ch := b.Dy() / 2
	for i, name := range names {
		row := image.Rect(b.Min.X, b.Min.Y+(i/3)*ch, b.Max.X, b.Min.Y+(i/3+1)*ch)
		xs := []int{b.Min.X, gap(img, row, b.Dx()/3), gap(img, row, 2*b.Dx()/3), b.Max.X}
		cell := image.Rect(xs[i%3], row.Min.Y, xs[i%3+1], row.Max.Y)
		dst := image.NewNRGBA(cell)
		box := image.Rectangle{Min: cell.Max, Max: cell.Min}
		for y := cell.Min.Y; y < cell.Max.Y; y++ {
			for x := cell.Min.X; x < cell.Max.X; x++ {
				c := color.NRGBAModel.Convert(img.At(x, y)).(color.NRGBA)
				if c.A < 200 {
					continue
				}
				c.A = 255
				dst.SetNRGBA(x, y, c)
				box = box.Union(image.Rect(x, y, x+1, y+1))
			}
		}
		o, _ := os.Create(filepath.Join(out, name+".png"))
		png.Encode(o, dst.SubImage(box.Inset(-4)))
		o.Close()
		fmt.Println(name, box.Dx(), "x", box.Dy())
	}
}

// gap returns the emptiest column (least opaque pixels) within 120 px of x, so a cut never slices an icon.
func gap(img image.Image, row image.Rectangle, x int) int {
	best, bestN := x, 1<<30
	for cx := x - 120; cx <= x+120; cx++ {
		n := 0
		for y := row.Min.Y; y < row.Max.Y; y++ {
			if color.NRGBAModel.Convert(img.At(cx, y)).(color.NRGBA).A >= 200 {
				n++
			}
		}
		if n < bestN {
			best, bestN = cx, n
		}
	}
	return best
}
