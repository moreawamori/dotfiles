// goda-fi.vim 用のファインダー・ファイラー設定モジュール
package main

import (
	"github.com/Shougo/goda-fi-ext/ext/column/filename"
	"github.com/Shougo/goda-fi-ext/ext/filter/converterhldir"
	"github.com/Shougo/goda-fi-ext/ext/filter/matcherfiles"
	"github.com/Shougo/goda-fi-ext/ext/filter/matcherhidden"
	"github.com/Shougo/goda-fi-ext/ext/filter/matcherrelative"
	"github.com/Shougo/goda-fi-ext/ext/filter/matchersubstring"
	"github.com/Shougo/goda-fi-ext/ext/filter/sorteralpha"
	"github.com/Shougo/goda-fi-ext/ext/filter/sortermtime"
	kindfile "github.com/Shougo/goda-fi-ext/ext/kind/file"
	"github.com/Shougo/goda-fi-ext/ext/kind/url"
	"github.com/Shougo/goda-fi-ext/ext/kind/word"
	"github.com/Shougo/goda-fi-ext/ext/source/buffer"
	"github.com/Shougo/goda-fi-ext/ext/source/file"
	"github.com/Shougo/goda-fi-ext/ext/source/fileexternal"
	"github.com/Shougo/goda-fi-ext/ext/source/fileold"
	"github.com/Shougo/goda-fi-ext/ext/source/filepoint"
	"github.com/Shougo/goda-fi-ext/ext/source/filerec"
	"github.com/Shougo/goda-fi-ext/ext/source/line"
	"github.com/Shougo/goda-fi-ext/ext/source/pathhistory"
	"github.com/Shougo/goda-fi-ext/ext/source/register"
	"github.com/Shougo/goda-fi-ext/ext/source/rg"
	"github.com/Shougo/goda-fi-ui-ff.vim/ui/ff"
	"github.com/Shougo/goda-fi-ui-filer.vim/ui/filer"
	"github.com/Shougo/goda-fi.vim/fi"
	"github.com/Shougo/goda-pm-ext/ext/fi/pmfi"
)

func main() {
	b := fi.New()

	// UI: ファジーファインダー (ff) とファイラー (filer)
	b.AddUI(ff.New())
	b.AddUI(filer.New())

	// ソース群: ファイル・履歴・バッファ・行検索・レジスタ・ripgrep・プラグイン一覧
	b.AddSource(file.New(file.Params{}))
	b.AddSource(filerec.New(filerec.Params{}))
	b.AddSource(fileold.New())
	b.AddSource(filepoint.New())
	b.AddSource(buffer.New())
	b.AddSource(line.New(line.Params{}))
	b.AddSource(register.New())
	b.AddSource(pathhistory.New())
	b.AddSource(pmfi.New())
	b.AddSource(newGitStatusSource())
	b.AddSource(newGitBranchSource())
	b.AddSource(rg.New(rg.Params{
		Args:     []string{"--smart-case", "--json"},
		Category: true,
		Highlights: rg.Highlights{
			Path:   "Directory",
			LineNr: "LineNr",
			Word:   "Search",
		},
	}))
	b.AddSource(fileexternal.New(fileexternal.Params{}))
	b.AddSourceAs("filegit", fileexternal.New(fileexternal.Params{
		Cmd: []string{"git", "ls-files", "-co", "--exclude-standard"},
	}))
	b.AddSourceAs("filerg", fileexternal.New(fileexternal.Params{
		Cmd:         []string{"rg", "--files", "--glob", "!.git", "--color", "never", "--no-messages"},
		UpdateItems: 50000,
	}))

	// フィルタ・ソーター・ディレクトリ強調コンバータ
	b.AddFilter(matchersubstring.New(matchersubstring.Params{
		HighlightMatched: "PmenuMatch",
	}))
	b.AddFilter(matcherhidden.New())
	b.AddFilter(matcherrelative.New())
	b.AddFilter(matcherfiles.New(matcherfiles.Params{}))
	b.AddFilter(sorteralpha.New())
	b.AddFilter(sortermtime.New())
	b.AddFilter(converterhldir.New(converterhldir.Params{
		HlGroup: converterhldir.Groups{"Directory", "Keyword"},
	}))

	// アイテム種別 (file / word / url) とファイラー用カラム
	b.AddKind(kindfile.New())
	b.AddKind(word.New())
	b.AddKind(url.New())
	b.AddKind(newGitStatusKind())
	b.AddKind(newGitBranchKind())
	b.AddColumn(filename.New(filename.DefaultParams()))

	// tabopen を open アクションのエイリアスとして登録する
	b.AddActionAlias("tabopen", "open")

	b.PatchGlobal(fi.Options{
		UI: "ff",
		UIParams: map[string]fi.Params{
			"ff": {
				"autoAction":            map[string]any{"name": "preview"},
				"floatingBorder":        "single",
				"previewFloating":       true,
				"previewFloatingBorder": "single",
			},
			"filer": {
				"split":          "no",
				"sort":           "filename",
				"sortTreesFirst": true,
			},
		},
		SourceOptions: map[string]fi.SourceOptions{
			"_": {
				Matchers:   []string{"matchersubstring"},
				IgnoreCase: new(true),
				SmartCase:  new(true),
			},
			"file": {
				Matchers:   []string{"matchersubstring", "matcherhidden"},
				Sorters:    []string{"sorteralpha"},
				Converters: []string{"converterhldir"},
			},
			"fileold": {
				Matchers:   []string{"matcherrelative", "matchersubstring"},
				Converters: []string{"converterhldir"},
			},
			"filegit": {
				Matchers:   []string{"matcherrelative", "matchersubstring"},
				Sorters:    []string{"sortermtime"},
				Converters: []string{"converterhldir"},
			},
			"filerec": {
				Matchers:   []string{"matchersubstring", "matcherhidden"},
				Sorters:    []string{"sortermtime"},
				Converters: []string{"converterhldir"},
			},
			"rg": {
				Matchers: []string{"matchersubstring", "matcherfiles"},
			},
		},
		KindOptions: map[string]fi.KindOptions{
			"file": {DefaultAction: "open"},
			"word": {DefaultAction: "append"},
			"url":       {DefaultAction: "browse"},
			"gitstatus": {DefaultAction: "toggleStage"},
			"gitbranch": {DefaultAction: "switch"},
		},
		ActionOptions: map[string]fi.ActionOptions{
			"tabopen":      {Quit: new(false)},
			"narrow":       {Quit: new(false)},
			"copy":         {Quit: new(false)},
			"move":         {Quit: new(false)},
			"link":         {Quit: new(false)},
			"paste":        {Quit: new(false)},
			"delete":       {Quit: new(false)},
			"trash":        {Quit: new(false)},
			"rename":       {Quit: new(false)},
			"newFile":      {Quit: new(false)},
			"newDirectory": {Quit: new(false)},
			"undo":         {Quit: new(false)},
		},
		ActionParams: map[string]fi.Params{
			"tabopen": {"command": "tabedit"},
		},
	})

	b.Main()
}
