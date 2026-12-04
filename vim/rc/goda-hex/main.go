// goda-hex.vim 用のバイナリエディタ設定モジュール
package main

import (
	"github.com/Shougo/goda-hex.vim/ext/analyzer/elf"
	"github.com/Shougo/goda-hex.vim/ext/analyzer/zip"
	hexui "github.com/Shougo/goda-hex.vim/ext/ui/hex"
	"github.com/Shougo/goda-hex.vim/hex"
)

func main() {
	b := hex.New()

	// UI と ELF / ZIP 解析アナライザを登録する
	b.AddUI(hexui.New())
	b.AddAnalyzer(elf.New())
	b.AddAnalyzer(zip.New())

	b.PatchGlobal(hex.Options{
		UI:        "hex",
		Analyzers: []string{"elf", "zip"},
		UIParams: map[string]hex.Params{
			"hex": {"split": "no"},
		},
	})

	b.Main()
}
