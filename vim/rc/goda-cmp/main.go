// goda-cmp.vim 用の補完設定モジュール (UI・ソース・フィルタを型安全に構成する)
package main

import (
	"context"

	"github.com/Shougo/goda-cmp-ext/ext/filter/converterremoveoverlap"
	"github.com/Shougo/goda-cmp-ext/ext/filter/convertertruncateabbr"
	"github.com/Shougo/goda-cmp-ext/ext/filter/matcherhead"
	"github.com/Shougo/goda-cmp-ext/ext/filter/matcherlength"
	"github.com/Shougo/goda-cmp-ext/ext/filter/matcherprefix"
	"github.com/Shougo/goda-cmp-ext/ext/filter/sortercmdlinehistory"
	"github.com/Shougo/goda-cmp-ext/ext/filter/sorterhead"
	"github.com/Shougo/goda-cmp-ext/ext/filter/sorterrank"
	"github.com/Shougo/goda-cmp-ext/ext/source/around"
	"github.com/Shougo/goda-cmp-ext/ext/source/buffer"
	"github.com/Shougo/goda-cmp-ext/ext/source/cmdline"
	"github.com/Shougo/goda-cmp-ext/ext/source/cmdlinehistory"
	"github.com/Shougo/goda-cmp-ext/ext/source/file"
	"github.com/Shougo/goda-cmp-ext/ext/source/input"
	"github.com/Shougo/goda-cmp-ext/ext/source/line"
	"github.com/Shougo/goda-cmp-ext/ext/source/register"
	"github.com/Shougo/goda-cmp-ext/ext/source/vim"
	"github.com/Shougo/goda-cmp-ui-inline.vim/ext/ui/inline"
	"github.com/Shougo/goda-cmp-ui-native.vim/ext/ui/native"
	"github.com/Shougo/goda-cmp-ui-pum.vim/ext/ui/pum"
	"github.com/Shougo/goda-cmp.vim/cmp"
	"github.com/Shougo/goda.vim/sdk"
	"github.com/delphinus/goda-cmp-ext-fuzzy.vim/ext/filter/matcherfuzzy"
	"github.com/delphinus/goda-cmp-ext-fuzzy.vim/ext/filter/matchernottyped"
	"github.com/delphinus/goda-cmp-ext-fuzzy.vim/ext/filter/sorterfuzzy"
	"github.com/delphinus/goda-cmp-ext-fuzzy.vim/ext/filter/sorterglobal"
	"github.com/delphinus/goda-cmp-ext-luasrc.vim/ext/source/luasrc"
	"github.com/yoshphys/goda-cmp-ext-vsnip/ext/source/vsnip"
)

// insertOnly はコマンドラインモード時にポストフィルタを素通しさせ、履歴順を保つためのラッパー
type insertOnly struct{ inner cmp.Filter }

func (f insertOnly) Name() string { return f.inner.Name() }

func (f insertOnly) Filter(ctx context.Context, in cmp.FilterInput) ([]cmp.Item, error) {
	if in.Context != nil && in.Context.Mode == "c" {
		return in.Items, nil
	}
	return f.inner.Filter(ctx, in)
}

func main() {
	// Neovim 側の組込 LSP 補完を非同期ブリッジ経由で取得する
	bridge := luasrc.NewBridge()

	b := cmp.New()

	// UI バックエンド (pum / インラインゴースト / ネイティブ)
	b.AddUI(pum.New())
	b.AddUI(inline.New())
	b.AddUI(native.New())

	// 補完ソース群を登録する (Vim / Neovim 共通ソース + LSP + スニペット)
	b.AddSource(around.New(around.Params{}))
	b.AddSource(buffer.New(buffer.Params{
		RequireSameFiletype: new(false),
		LimitBytes:          50000,
		FromAltBuf:          true,
		ForceCollect:        true,
	}))
	b.AddSource(file.New(file.Params{FilenameChars: "[:keyword:]."}))
	b.AddSource(line.New(line.Params{}))
	b.AddSource(register.New(register.Params{Registers: `0123456789"#:`, ExtractWords: true}))
	b.AddSource(input.New())
	b.AddSource(cmdline.New())
	b.AddSource(cmdlinehistory.New(cmdlinehistory.Params{}))
	b.AddSource(vim.New())
	b.AddSource(bridge.Source("nvimlsp", luasrc.NvimLSPModule))
	b.AddSource(vsnip.New())

	// 各種マッチャー・ソーター・コンバータを登録する
	b.AddFilter(matcherhead.New(matcherhead.Params{}))
	b.AddFilter(matcherprefix.New(matcherprefix.Params{}))
	b.AddFilter(matcherlength.New())
	b.AddFilter(sorterrank.New())
	b.AddFilter(sorterhead.New())
	b.AddFilter(sortercmdlinehistory.New(sortercmdlinehistory.Params{}))
	b.AddFilter(converterremoveoverlap.New())
	b.AddFilter(convertertruncateabbr.New(convertertruncateabbr.Params{MaxWidth: 24}))
	b.AddFilter(matcherfuzzy.New())
	b.AddFilter(matchernottyped.New())
	b.AddFilter(sorterfuzzy.New())
	// 全ソース横断ソート (LSP とスニペット候補を上位に優先配置する)
	b.AddFilter(insertOnly{sorterglobal.New(map[string]int{
		"nvimlsp": 50,
		"vsnip":   20,
	})})

	configure(b)

	// LSP ブリッジプラグインを含めてホストプロセスを起動する
	b.Main(bridge)
}

func configure(b *cmp.Builder) {
	// Vim/Neovim 共通の基本ソース (Neovim の場合は goda-cmp.vim 側で nvimlsp を先頭に追加)
	commonSources := []string{"vsnip", "around", "buffer", "file", "register"}

	b.PatchGlobal(cmp.Config{
		UI: "pum",
		// 補完候補が 1 件のときのみインライン表示へ自動で切り替える
		DynamicUI: func(_ context.Context, _ sdk.Host, a cmp.DynamicUIArgs) (string, error) {
			if a.Context.Mode != "t" && len(a.Items) == 1 {
				return "inline", nil
			}
			return "pum", nil
		},
		AutoCompleteEvents: []string{
			"CmdlineEnter",
			"CmdlineChanged",
			"InsertEnter",
			"TextChangedI",
			"TextChangedP",
			"TextChangedT",
		},
		Sources:     commonSources,
		PostFilters: []string{"sorterglobal"},
		CmdlineSources: map[string][]string{
			":": {"cmdline", "cmdlinehistory", "register"},
			">": {"input", "cmdlinehistory", "file", "around"},
			"/": {"around", "line"},
			"?": {"around", "line"},
			"-": {"around", "line"},
		},
		SourceOptions: map[string]cmp.SourceOption{
			"_": {
				IgnoreCase:            new(true),
				Matchers:              []string{"matcherfuzzy"},
				Sorters:               []string{"sorterfuzzy"},
				Converters:            []string{"converterremoveoverlap"},
				Timeout:               new(1000),
				MinAutoCompleteLength: new(2),
			},
			"around": {
				Mark:     "A",
				Matchers: []string{"matcherfuzzy", "matchernottyped"},
			},
			"buffer": {
				Mark:     "B",
				Matchers: []string{"matcherfuzzy", "matchernottyped"},
			},
			"cmdline": {
				IsVolatile:             new(true),
				Mark:                   "CmdL",
				Matchers:               []string{"matcherhead", "matcherlength"},
				Sorters:                []string{"sortercmdlinehistory"},
				ForceCompletionPattern: `\S/\S*|\.\w*`,
				MinAutoCompleteLength:  new(1),
			},
			"cmdlinehistory": {
				Mark:     "Hist",
				Matchers: []string{"matcherhead"},
				Sorters:  []string{},
			},
			"file": {
				Mark:                   "F",
				IsVolatile:             new(true),
				VolatilePattern:        "/",
				MinAutoCompleteLength:  new(1000),
				ForceCompletionPattern: `\S/\S*`,
			},
			"input": {
				Mark:                   "input",
				IsVolatile:             new(true),
				ForceCompletionPattern: `\S/\S*`,
				Sorters:                []string{"sortercmdlinehistory"},
			},
			"line": {Mark: "line"},
			"nvimlsp": {
				Mark:                   "LSP",
				ForceCompletionPattern: `\.\w*|::\w*|->\w*`,
				Dup:                    "force",
				MinAutoCompleteLength:  new(1),
			},
			"register": {Mark: "reg"},
			"vim":      {Mark: "vim", IsVolatile: new(true)},
			"vsnip":    {Mark: "vs", Dup: "keep"},
		},
	})

	// Vim script バッファでは Vim 補完・コマンドライン補完を優先する
	b.PatchFiletype("vim", cmp.Config{
		SpecialBufferCompletion: new(true),
		Sources:                 append([]string{"vim", "cmdline"}, commonSources...),
	})
}
