// goda-term.vim 用のターミナル・シェル UI 設定モジュール
package main

import (
	"os"

	"github.com/Shougo/goda-term-ui-shell.vim/ext/ui/shell"
	"github.com/Shougo/goda-term-ui-terminal.vim/ext/ui/terminal"
	"github.com/Shougo/goda-term.vim/term"
)

func main() {
	b := term.New()

	// シェル UI とターミナル UI を登録する
	b.AddUI(shell.New())
	b.AddUI(terminal.New())

	// 起動するシェルは環境変数 $SHELL を優先し、未設定時は bash にフォールバックする
	userShell := os.Getenv("SHELL")
	if userShell == "" {
		userShell = "bash"
	}

	b.PatchGlobal(term.Options{
		UIParams: map[string]term.Params{
			"shell": {
				"shellHistoryPath": "~/.cache/goda-term-shell-history",
			},
			"terminal": {
				"command": []string{userShell},
			},
		},
	})

	b.Main()
}
