// goda-pm.vim 用のプラグイン管理設定 (起動時に読まれるステートを生成する Go モジュール)
package main

import (
	"context"
	"os"
	"path/filepath"

	"github.com/Shougo/goda-pm-ext-lazy.vim/ext/lazy"
	"github.com/Shougo/goda-pm-ext/ext/installer"
	"github.com/Shougo/goda-pm-ext/ext/protocol/git"
	"github.com/Shougo/goda-pm-ext/ext/protocol/http"
	"github.com/Shougo/goda-pm-ext/ext/toml"
	"github.com/Shougo/goda-pm.vim/pm"
)

func main() {
	b := pm.New()
	// Git / HTTP プロトコルとプラグインインストーラ拡張を登録する
	b.AddProtocol(git.New())
	b.AddProtocol(http.New())
	b.AddExt(installer.New())
	b.SetConfig(config)
	b.Main()
}

func config(ctx context.Context, c *pm.ConfigArgs) (*pm.ConfigReturn, error) {
	hasNvim := c.IsNvim()

	// ステート生成時に先頭へインライン展開する基本設定ファイル群を指定する
	c.Options.InlineVimrcs = []string{
		"$BASE_DIR/init.rc.vim",
		"$BASE_DIR/option.rc.vim",
		"$BASE_DIR/mapping.rc.vim",
	}
	if hasNvim {
		c.Options.InlineVimrcs = append(
			c.Options.InlineVimrcs,
			"$BASE_DIR/neovim.rc.vim",
		)
	}

	// インストーラ拡張の動作設定 (差分チェックとログ保存先)
	c.Options.ExtParams["installer"] = pm.Params{
		"checkDiff":   true,
		"logFilePath": "~/.cache/goda-pm/installer-log.txt",
	}
	c.Options.Protocols = []string{"git", "http"}

	// 同名プラグインが後から読み込まれた場合に上書きできるようマップで管理する
	recordPlugins := map[string]pm.Plugin{}
	var names []string
	record := func(p pm.Plugin) {
		if _, ok := recordPlugins[p.Name()]; !ok {
			names = append(names, p.Name())
		}
		recordPlugins[p.Name()] = p
	}
	ftplugins := map[string]string{}
	var hooksFiles []string
	var multipleHooks []pm.MultipleHook

	baseDir, err := c.Expand(ctx, "$BASE_DIR")
	if err != nil {
		return nil, err
	}

	// 読み込む TOML ファイルの一覧とデフォルト属性を定義する
	type tomlEntry struct {
		path     string
		options  pm.Plugin
		optional bool
	}
	entries := []tomlEntry{
		{path: "$BASE_DIR/base.toml", options: pm.Plugin{"lazy": false}},
		{path: "$BASE_DIR/goda.toml", options: pm.Plugin{"lazy": true, "depends": "goda.vim"}},
		{path: "$BASE_DIR/lazy.toml", options: pm.Plugin{"lazy": true}},
		{path: "$BASE_DIR/ft.toml", options: pm.Plugin{"lazy": true}},
	}
	// Neovim 専用プラグインは Neovim 起動時のみ読み込む
	if hasNvim {
		entries = append(entries, tomlEntry{
			path:    "$BASE_DIR/neovim.toml",
			options: pm.Plugin{"lazy": true},
		})
	}
	// マシン固有のローカル TOML があれば追加で読み込む
	entries = append(entries,
		tomlEntry{path: filepath.Join(baseDir, "local.toml"), options: pm.Plugin{"lazy": false}, optional: true},
		tomlEntry{path: filepath.Join(baseDir, "local_lazy.toml"), options: pm.Plugin{"lazy": true}, optional: true},
	)

	for _, e := range entries {
		if e.optional {
			if _, statErr := os.Stat(e.path); statErr != nil {
				continue
			}
		}
		t, err := toml.Load(ctx, c.Host, e.path, e.options)
		if err != nil {
			return nil, err
		}
		for _, p := range t.Plugins {
			record(p)
		}
		pm.MergeFtplugins(ftplugins, t.Ftplugins)
		multipleHooks = append(multipleHooks, t.MultipleHooks...)
		if t.HooksFile != "" {
			hooksFiles = append(hooksFiles, t.HooksFile)
		}
	}

	plugins := make([]pm.Plugin, 0, len(names))
	for _, n := range names {
		plugins = append(plugins, recordPlugins[n])
	}

	// 遅延ロード用の起動スクリプトを生成する
	lazyResult, err := lazy.MakeState(ctx, c.Host, plugins)
	if err != nil {
		return nil, err
	}

	// 設定ファイルの変更検知対象を登録する (サブディレクトリ内の .go / go.mod も含める)
	checkFiles, err := filepath.Glob(filepath.Join(baseDir, "*"))
	if err != nil {
		return nil, err
	}
	if goFiles, err := filepath.Glob(filepath.Join(baseDir, "*", "*.go")); err == nil {
		checkFiles = append(checkFiles, goFiles...)
	}
	if modFiles, err := filepath.Glob(filepath.Join(baseDir, "*", "go.mod")); err == nil {
		checkFiles = append(checkFiles, modFiles...)
	}

	return &pm.ConfigReturn{
		CheckFiles:    checkFiles,
		Ftplugins:     ftplugins,
		HooksFiles:    hooksFiles,
		MultipleHooks: multipleHooks,
		Plugins:       lazyResult.Plugins,
		StateLines:    lazyResult.StateLines,
	}, nil
}
