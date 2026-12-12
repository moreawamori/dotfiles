// goda-fi 用の Git カスタム拡張 (gitstatus + ハンクツリー展開 / gitbranch)
// 外部依存ゼロ・Vim/Neovim 両対応でファイル単位・ハンク単位の stage / unstage / restore / commit / branch 切替を提供する
package main

import (
	"bytes"
	"context"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"strconv"
	"strings"

	"github.com/Shougo/goda-fi.vim/fi"
	"github.com/Shougo/goda.vim/sdk"
)

type gitStatusActionData struct {
	Root       string `json:"root"`
	Path       string `json:"path"`
	XY         string `json:"xy"`
	Staged     bool   `json:"staged"`
	Clean      bool   `json:"clean,omitempty"`
	IsHunk     bool   `json:"isHunk,omitempty"`
	HunkHeader string `json:"hunkHeader,omitempty"`
	Patch      string `json:"patch,omitempty"`
	LineNr     int    `json:"lineNr,omitempty"`
}

type gitBranchActionData struct {
	Root    string `json:"root"`
	Branch  string `json:"branch"`
	Current bool   `json:"current"`
}

func runGit(ctx context.Context, dir string, args ...string) (string, error) {
	return runGitWithStdin(ctx, dir, "", args...)
}

func runGitWithStdin(ctx context.Context, dir, stdin string, args ...string) (string, error) {
	cmdArgs := append([]string{"-C", dir}, args...)
	cmd := exec.CommandContext(ctx, "git", cmdArgs...)
	if stdin != "" {
		cmd.Stdin = strings.NewReader(stdin)
	}
	var out, errBuf bytes.Buffer
	cmd.Stdout = &out
	cmd.Stderr = &errBuf
	if err := cmd.Run(); err != nil {
		msg := strings.TrimSpace(errBuf.String())
		if msg == "" {
			msg = err.Error()
		}
		return "", fmt.Errorf("git %s: %s", strings.Join(args, " "), msg)
	}
	return out.String(), nil
}

func gitRepoRoot(ctx context.Context, cwd string) (string, error) {
	out, err := runGit(ctx, cwd, "rev-parse", "--show-toplevel")
	if err != nil {
		return "", err
	}
	return strings.TrimSpace(out), nil
}

func resolveRepoRoot(ctx context.Context, items []fi.Item, contextPath string) (string, error) {
	for _, item := range items {
		if d, ok := decodeStatusData(item); ok && d.Root != "" {
			return d.Root, nil
		}
		if d, ok := decodeBranchData(item); ok && d.Root != "" {
			return d.Root, nil
		}
	}
	cwd := contextPath
	if cwd == "" {
		var err error
		cwd, err = os.Getwd()
		if err != nil {
			return "", err
		}
	}
	return gitRepoRoot(ctx, cwd)
}

func vimEcho(ctx context.Context, h sdk.Host, msg string) {
	escaped := strings.ReplaceAll(msg, "'", "''")
	_ = h.Cmd(ctx, fmt.Sprintf("echomsg '%s'", escaped))
}

func vimInput(ctx context.Context, h sdk.Host, prompt string) (string, error) {
	res, err := h.Call(ctx, "input", prompt)
	if err != nil {
		return "", err
	}
	s, _ := res.(string)
	return strings.TrimSpace(s), nil
}

// ----------------------------------------------------------------------------
// Unified Diff パーサ (ハンク単位の独立パッチを生成する)
// ----------------------------------------------------------------------------

type parsedHunk struct {
	Header  string
	Summary string
	Patch   string
	LineNr  int
}

var hunkNewLineRe = regexp.MustCompile(`\+(\d+)`)

func parseDiffHunks(diffText string) []parsedHunk {
	diffText = strings.ReplaceAll(diffText, "\r\n", "\n")
	if strings.TrimSpace(diffText) == "" {
		return nil
	}
	lines := strings.Split(strings.TrimRight(diffText, "\n"), "\n")

	var headerLines []string
	var hunks []parsedHunk
	var curLines []string
	var curHeader string

	flush := func() {
		if curHeader == "" || len(curLines) == 0 {
			return
		}
		lineNr := 1
		if m := hunkNewLineRe.FindStringSubmatch(curHeader); len(m) == 2 {
			if n, err := strconv.Atoi(m[1]); err == nil && n > 0 {
				lineNr = n
			}
		}
		// 最初の追加/削除行をサマリーとして添える
		summary := ""
		for _, l := range curLines[1:] {
			if (strings.HasPrefix(l, "+") || strings.HasPrefix(l, "-")) && strings.TrimSpace(l[1:]) != "" {
				summary = strings.TrimSpace(l)
				if runes := []rune(summary); len(runes) > 36 {
					summary = string(runes[:36]) + "…"
				}
				break
			}
		}
		patch := strings.Join(headerLines, "\n") + "\n" + strings.Join(curLines, "\n") + "\n"
		hunks = append(hunks, parsedHunk{
			Header:  curHeader,
			Summary: summary,
			Patch:   patch,
			LineNr:  lineNr,
		})
	}

	inHunk := false
	for _, l := range lines {
		if strings.HasPrefix(l, "@@ ") {
			flush()
			inHunk = true
			curHeader = l
			curLines = []string{l}
			continue
		}
		if !inHunk {
			headerLines = append(headerLines, l)
		} else {
			curLines = append(curLines, l)
		}
	}
	flush()
	return hunks
}

// ----------------------------------------------------------------------------
// Source & Kind: gitstatus (ファイル行 + o キーによるハンクツリー展開対応)
// ----------------------------------------------------------------------------

type gitStatusSource struct{}

func newGitStatusSource() *gitStatusSource { return &gitStatusSource{} }
func (*gitStatusSource) Name() string      { return "gitstatus" }
func (*gitStatusSource) Kind() string      { return "gitstatus" }

func (*gitStatusSource) Gather(ctx context.Context, _ sdk.Host, a fi.GatherArgs, emit func([]fi.Item) error) error {
	// ツリー展開 (o キー): 親ファイル配下のハンク一覧を収集する
	if a.Parent != nil {
		d, ok := decodeStatusData(*a.Parent)
		if !ok || d.Clean || d.IsHunk || d.XY == "??" {
			return emit(nil)
		}
		return gatherFileHunks(ctx, d, emit)
	}

	cwd := a.Context.Path
	if cwd == "" {
		var err error
		cwd, err = os.Getwd()
		if err != nil {
			return err
		}
	}
	root, err := gitRepoRoot(ctx, cwd)
	if err != nil {
		return err
	}

	out, err := runGit(ctx, root, "-c", "core.quotePath=false", "status", "--porcelain=v1", "--branch", "-uall")
	if err != nil {
		return err
	}

	var branchHeader string
	var items []fi.Item
	for _, line := range strings.Split(strings.TrimRight(out, "\n"), "\n") {
		if strings.HasPrefix(line, "## ") {
			branchHeader = strings.TrimSpace(strings.TrimPrefix(line, "## "))
			continue
		}
		if len(line) < 4 {
			continue
		}
		xy := line[:2]
		relPath := strings.TrimSpace(line[3:])
		if idx := strings.Index(relPath, " -> "); idx >= 0 {
			relPath = relPath[idx+4:]
		}
		relPath = strings.Trim(relPath, `"`)

		x, y := xy[0], xy[1]
		staged := x != ' ' && x != '?'
		hlGroup := "DiffChange"
		switch {
		case xy == "??":
			hlGroup = "Special"
		case x == 'D' || y == 'D':
			hlGroup = "DiffDelete"
		case staged && y == ' ':
			hlGroup = "DiffAdd"
		case staged && y != ' ':
			hlGroup = "WarningMsg"
		}

		badge := fmt.Sprintf("[%s]", xy)
		display := fmt.Sprintf("%s %s", badge, relPath)
		// 追跡済みファイルは o キーでハンク一覧へツリー展開できるようにする
		expandable := xy != "??"
		items = append(items, fi.Item{
			Word:     relPath,
			Display:  display,
			Kind:     "gitstatus",
			IsTree:   expandable,
			TreePath: relPath,
			Action: gitStatusActionData{
				Root:   root,
				Path:   relPath,
				XY:     xy,
				Staged: staged,
			},
			Highlights: []fi.Highlight{
				{
					Name:    "goda_fi_gitstatus_badge",
					HlGroup: hlGroup,
					Col:     1,
					Width:   len(badge),
				},
			},
		})
	}
	// 差分が 0 件でも a (chooseAction) や C (commit) / push / pull / amend を起動できるよう
	// gitstatus 種別のクリーン状態アイテムを 1 件返す
	if len(items) == 0 {
		badge := "[clean]"
		summary := branchHeader
		if summary == "" {
			summary = "working tree clean"
		}
		hlGroup := "DiffAdd"
		if strings.Contains(branchHeader, "ahead") || strings.Contains(branchHeader, "behind") {
			hlGroup = "WarningMsg"
		}
		items = append(items, fi.Item{
			Word:    summary,
			Display: fmt.Sprintf("%s %s", badge, summary),
			Kind:    "gitstatus",
			IsTree:  false,
			Action: gitStatusActionData{
				Root:  root,
				Clean: true,
			},
			Highlights: []fi.Highlight{
				{
					Name:    "goda_fi_gitstatus_badge",
					HlGroup: hlGroup,
					Col:     1,
					Width:   len(badge),
				},
			},
		})
	}
	return emit(items)
}

func gatherFileHunks(ctx context.Context, d gitStatusActionData, emit func([]fi.Item) error) error {
	var items []fi.Item

	appendHunks := func(staged bool, diffArgs ...string) {
		out, err := runGit(ctx, d.Root, diffArgs...)
		if err != nil || strings.TrimSpace(out) == "" {
			return
		}
		badge := "[U]"
		hl := "DiffChange"
		if staged {
			badge = "[S]"
			hl = "DiffAdd"
		}
		for i, hk := range parseDiffHunks(out) {
			// @@ -a,b +c,d @@ の範囲部分を見やすく抽出する
			shortHdr := hk.Header
			if end := strings.Index(shortHdr[3:], " @@"); end >= 0 {
				shortHdr = shortHdr[:3+end+3]
			}
			display := fmt.Sprintf("%s %s", badge, shortHdr)
			if hk.Summary != "" {
				display += "  " + hk.Summary
			}
			items = append(items, fi.Item{
				Word:     fmt.Sprintf("%s#%d %s", d.Path, i+1, hk.Header),
				Display:  display,
				Kind:     "gitstatus",
				IsTree:   false,
				TreePath: fmt.Sprintf("%s/#%s-%d", d.Path, badge, i+1),
				Action: gitStatusActionData{
					Root:       d.Root,
					Path:       d.Path,
					XY:         d.XY,
					Staged:     staged,
					IsHunk:     true,
					HunkHeader: hk.Header,
					Patch:      hk.Patch,
					LineNr:     hk.LineNr,
				},
				Highlights: []fi.Highlight{
					{
						Name:    "goda_fi_githunk_badge",
						HlGroup: hl,
						Col:     1,
						Width:   len(badge),
					},
				},
			})
		}
	}

	// ステージ済みハンク [S] → 未ステージハンク [U] の順で並べる
	appendHunks(true, "diff", "--cached", "--no-color", "--", d.Path)
	appendHunks(false, "diff", "--no-color", "--", d.Path)

	return emit(items)
}

type gitStatusKind struct{}

func newGitStatusKind() *gitStatusKind { return &gitStatusKind{} }
func (*gitStatusKind) Name() string    { return "gitstatus" }

func decodeStatusData(item fi.Item) (gitStatusActionData, bool) {
	if d, ok := item.Action.(gitStatusActionData); ok {
		return d, d.Path != "" || (d.Clean && d.Root != "")
	}
	m, ok := item.Action.(map[string]any)
	if !ok {
		return gitStatusActionData{}, false
	}
	d := gitStatusActionData{}
	d.Root, _ = m["root"].(string)
	d.Path, _ = m["path"].(string)
	d.XY, _ = m["xy"].(string)
	d.Staged, _ = m["staged"].(bool)
	d.Clean, _ = m["clean"].(bool)
	d.IsHunk, _ = m["isHunk"].(bool)
	d.HunkHeader, _ = m["hunkHeader"].(string)
	d.Patch, _ = m["patch"].(string)
	if ln, ok := sdk.Int(m["lineNr"]); ok {
		d.LineNr = ln
	}
	return d, d.Path != "" || (d.Clean && d.Root != "")
}

func applyHunkPatch(ctx context.Context, root, patch string, args ...string) error {
	_, err := runGitWithStdin(ctx, root, patch, append(args, "-")...)
	return err
}

func (k *gitStatusKind) Actions() map[string]fi.Action {
	openFile := func(ctx context.Context, h sdk.Host, a fi.ActionArgs) (fi.ActionResult, error) {
		opened := 0
		for _, item := range a.Items {
			d, ok := decodeStatusData(item)
			if !ok || d.Clean || d.Path == "" {
				continue
			}
			full := filepath.Join(d.Root, d.Path)
			escaped, err := h.Call(ctx, "fnameescape", full)
			if err != nil {
				return fi.ActionResult{}, err
			}
			cmd := "edit " + fmt.Sprint(escaped)
			if d.IsHunk && d.LineNr > 0 {
				cmd = fmt.Sprintf("edit +%d %s", d.LineNr, fmt.Sprint(escaped))
			}
			if err := h.Cmd(ctx, cmd); err != nil {
				return fi.ActionResult{}, err
			}
			opened++
		}
		if opened == 0 {
			vimEcho(ctx, h, "goda-fi git: no file to open")
			return fi.ActionResult{Flags: fi.Persist}, nil
		}
		return fi.ActionResult{Flags: fi.None}, nil
	}

	return map[string]fi.Action{
		"toggleStage": {
			Description: "Stage / Unstage を切り替える (ファイル・ハンク両対応)",
			Run: func(ctx context.Context, h sdk.Host, a fi.ActionArgs) (fi.ActionResult, error) {
				var fileStage, fileUnstage []string
				var hunkStage, hunkUnstage []gitStatusActionData
				var root string
				sawClean := false

				for _, item := range a.Items {
					d, ok := decodeStatusData(item)
					if !ok {
						continue
					}
					if d.Clean || d.Path == "" {
						sawClean = true
						continue
					}
					root = d.Root
					if d.IsHunk {
						if !d.Staged {
							hunkStage = append(hunkStage, d)
						} else {
							hunkUnstage = append(hunkUnstage, d)
						}
						continue
					}
					if d.XY == "??" || (len(d.XY) == 2 && d.XY[1] != ' ') {
						fileStage = append(fileStage, d.Path)
					} else {
						fileUnstage = append(fileUnstage, d.Path)
					}
				}
				if root == "" {
					if sawClean {
						vimEcho(ctx, h, "goda-fi git: working tree is clean (press 'a' for actions)")
					}
					return fi.ActionResult{Flags: fi.Persist}, nil
				}
				stagedCount, unstagedCount := 0, 0
				// 同一ファイル内の複数ハンク適用時の行ズレを防ぐため後ろから適用する
				for i := len(hunkStage) - 1; i >= 0; i-- {
					if err := applyHunkPatch(ctx, hunkStage[i].Root, hunkStage[i].Patch, "apply", "--cached", "--recount"); err != nil {
						return fi.ActionResult{Flags: fi.Persist}, err
					}
					stagedCount++
				}
				for i := len(hunkUnstage) - 1; i >= 0; i-- {
					if err := applyHunkPatch(ctx, hunkUnstage[i].Root, hunkUnstage[i].Patch, "apply", "--cached", "--reverse", "--recount"); err != nil {
						return fi.ActionResult{Flags: fi.Persist}, err
					}
					unstagedCount++
				}
				if len(fileStage) > 0 {
					if _, err := runGit(ctx, root, append([]string{"add", "--"}, fileStage...)...); err != nil {
						return fi.ActionResult{Flags: fi.Persist}, err
					}
					stagedCount += len(fileStage)
				}
				if len(fileUnstage) > 0 {
					if _, err := runGit(ctx, root, append([]string{"restore", "--staged", "--"}, fileUnstage...)...); err != nil {
						return fi.ActionResult{Flags: fi.Persist}, err
					}
					unstagedCount += len(fileUnstage)
				}
				vimEcho(ctx, h, fmt.Sprintf("goda-fi git: staged %d / unstaged %d", stagedCount, unstagedCount))
				return fi.ActionResult{Flags: fi.Persist | fi.RefreshItems}, nil
			},
		},
		"stage": {
			Description: "選択ファイル / ハンクを Stage する",
			Run: func(ctx context.Context, h sdk.Host, a fi.ActionArgs) (fi.ActionResult, error) {
				var filePaths []string
				var hunkItems []gitStatusActionData
				var root string
				for _, item := range a.Items {
					d, ok := decodeStatusData(item)
					if !ok || d.Clean || d.Path == "" {
						continue
					}
					root = d.Root
					if d.IsHunk {
						if !d.Staged {
							hunkItems = append(hunkItems, d)
						}
						continue
					}
					filePaths = append(filePaths, d.Path)
				}
				count := 0
				for i := len(hunkItems) - 1; i >= 0; i-- {
					if err := applyHunkPatch(ctx, hunkItems[i].Root, hunkItems[i].Patch, "apply", "--cached", "--recount"); err != nil {
						return fi.ActionResult{Flags: fi.Persist}, err
					}
					count++
				}
				if root != "" && len(filePaths) > 0 {
					if _, err := runGit(ctx, root, append([]string{"add", "--"}, filePaths...)...); err != nil {
						return fi.ActionResult{Flags: fi.Persist}, err
					}
					count += len(filePaths)
				}
				if count == 0 {
					return fi.ActionResult{Flags: fi.Persist}, nil
				}
				vimEcho(ctx, h, fmt.Sprintf("goda-fi git: staged %d item(s)", count))
				return fi.ActionResult{Flags: fi.Persist | fi.RefreshItems}, nil
			},
		},
		"unstage": {
			Description: "選択ファイル / ハンクの Stage を取り消す",
			Run: func(ctx context.Context, h sdk.Host, a fi.ActionArgs) (fi.ActionResult, error) {
				var filePaths []string
				var hunkItems []gitStatusActionData
				var root string
				for _, item := range a.Items {
					d, ok := decodeStatusData(item)
					if !ok || d.Clean || d.Path == "" {
						continue
					}
					root = d.Root
					if d.IsHunk {
						if d.Staged {
							hunkItems = append(hunkItems, d)
						}
						continue
					}
					filePaths = append(filePaths, d.Path)
				}
				count := 0
				for i := len(hunkItems) - 1; i >= 0; i-- {
					if err := applyHunkPatch(ctx, hunkItems[i].Root, hunkItems[i].Patch, "apply", "--cached", "--reverse", "--recount"); err != nil {
						return fi.ActionResult{Flags: fi.Persist}, err
					}
					count++
				}
				if root != "" && len(filePaths) > 0 {
					if _, err := runGit(ctx, root, append([]string{"restore", "--staged", "--"}, filePaths...)...); err != nil {
						return fi.ActionResult{Flags: fi.Persist}, err
					}
					count += len(filePaths)
				}
				if count == 0 {
					return fi.ActionResult{Flags: fi.Persist}, nil
				}
				vimEcho(ctx, h, fmt.Sprintf("goda-fi git: unstaged %d item(s)", count))
				return fi.ActionResult{Flags: fi.Persist | fi.RefreshItems}, nil
			},
		},
		"commit": {
			Description: "ステージ済み変更を git commit する",
			Run: func(ctx context.Context, h sdk.Host, a fi.ActionArgs) (fi.ActionResult, error) {
				root, err := resolveRepoRoot(ctx, a.Items, a.Context.Path)
				if err != nil {
					return fi.ActionResult{Flags: fi.Persist}, err
				}
				msg, err := vimInput(ctx, h, "Commit message: ")
				if err != nil || msg == "" {
					vimEcho(ctx, h, "goda-fi git: commit cancelled")
					return fi.ActionResult{Flags: fi.Persist}, nil
				}
				out, err := runGit(ctx, root, "commit", "-m", msg)
				if err != nil {
					return fi.ActionResult{Flags: fi.Persist}, err
				}
				firstLine := strings.SplitN(strings.TrimSpace(out), "\n", 2)[0]
				vimEcho(ctx, h, "goda-fi git: "+firstLine)
				return fi.ActionResult{Flags: fi.Persist | fi.RefreshItems}, nil
			},
		},
		"amend": {
			Description: "直前のコミットを修正する (空入力で --no-edit)",
			Run: func(ctx context.Context, h sdk.Host, a fi.ActionArgs) (fi.ActionResult, error) {
				root, err := resolveRepoRoot(ctx, a.Items, a.Context.Path)
				if err != nil {
					return fi.ActionResult{Flags: fi.Persist}, err
				}
				msg, err := vimInput(ctx, h, "Amend message (empty = --no-edit): ")
				if err != nil {
					return fi.ActionResult{Flags: fi.Persist}, nil
				}
				var out string
				if msg == "" {
					out, err = runGit(ctx, root, "commit", "--amend", "--no-edit")
				} else {
					out, err = runGit(ctx, root, "commit", "--amend", "-m", msg)
				}
				if err != nil {
					return fi.ActionResult{Flags: fi.Persist}, err
				}
				firstLine := strings.SplitN(strings.TrimSpace(out), "\n", 2)[0]
				vimEcho(ctx, h, "goda-fi git: "+firstLine)
				return fi.ActionResult{Flags: fi.Persist | fi.RefreshItems}, nil
			},
		},
		"commitEdit": {
			Description: "エディタ付きターミナルで複数行コミット (git commit -v)",
			Run: func(ctx context.Context, h sdk.Host, a fi.ActionArgs) (fi.ActionResult, error) {
				root, err := resolveRepoRoot(ctx, a.Items, a.Context.Path)
				if err != nil {
					return fi.ActionResult{Flags: fi.Persist}, err
				}
				escaped, err := h.Call(ctx, "shellescape", root)
				if err != nil {
					return fi.ActionResult{Flags: fi.Persist}, err
				}
				if err := h.Cmd(ctx, fmt.Sprintf("botright split | terminal git -C %s commit -v", fmt.Sprint(escaped))); err != nil {
					return fi.ActionResult{Flags: fi.Persist}, err
				}
				return fi.ActionResult{Flags: fi.None}, nil
			},
		},
		"push": {
			Description: "リモートへ git push する",
			Run: func(ctx context.Context, h sdk.Host, a fi.ActionArgs) (fi.ActionResult, error) {
				root, err := resolveRepoRoot(ctx, a.Items, a.Context.Path)
				if err != nil {
					return fi.ActionResult{Flags: fi.Persist}, err
				}
				vimEcho(ctx, h, "goda-fi git: pushing...")
				if _, err := runGit(ctx, root, "push"); err != nil {
					return fi.ActionResult{Flags: fi.Persist}, err
				}
				vimEcho(ctx, h, "goda-fi git: push completed")
				return fi.ActionResult{Flags: fi.Persist | fi.RefreshItems}, nil
			},
		},
		"pull": {
			Description: "リモートから git pull --ff-only する",
			Run: func(ctx context.Context, h sdk.Host, a fi.ActionArgs) (fi.ActionResult, error) {
				root, err := resolveRepoRoot(ctx, a.Items, a.Context.Path)
				if err != nil {
					return fi.ActionResult{Flags: fi.Persist}, err
				}
				out, err := runGit(ctx, root, "pull", "--ff-only")
				if err != nil {
					return fi.ActionResult{Flags: fi.Persist}, err
				}
				firstLine := strings.SplitN(strings.TrimSpace(out), "\n", 2)[0]
				vimEcho(ctx, h, "goda-fi git: "+firstLine)
				return fi.ActionResult{Flags: fi.Persist | fi.RefreshItems}, nil
			},
		},
		"restore": {
			Description: "未ステージ変更を破棄する (ファイル・ハンク両対応)",
			Run: func(ctx context.Context, h sdk.Host, a fi.ActionArgs) (fi.ActionResult, error) {
				var filePaths []string
				var hunkItems []gitStatusActionData
				var root string
				for _, item := range a.Items {
					d, ok := decodeStatusData(item)
					if !ok || d.Clean || d.Path == "" || d.XY == "??" {
						continue
					}
					root = d.Root
					if d.IsHunk {
						if !d.Staged {
							hunkItems = append(hunkItems, d)
						}
					} else {
						filePaths = append(filePaths, d.Path)
					}
				}
				total := len(filePaths) + len(hunkItems)
				if root == "" || total == 0 {
					return fi.ActionResult{Flags: fi.Persist}, nil
				}
				ans, err := vimInput(ctx, h, fmt.Sprintf("Restore %d item(s)? [y/N]: ", total))
				if err != nil || (ans != "y" && ans != "Y") {
					vimEcho(ctx, h, "goda-fi git: restore cancelled")
					return fi.ActionResult{Flags: fi.Persist}, nil
				}
				// ハンクは後ろから適用すると行ズレを防げる
				for i := len(hunkItems) - 1; i >= 0; i-- {
					if err := applyHunkPatch(ctx, root, hunkItems[i].Patch, "apply", "--reverse", "--recount"); err != nil {
						return fi.ActionResult{Flags: fi.Persist}, err
					}
				}
				if len(filePaths) > 0 {
					if _, err := runGit(ctx, root, append([]string{"restore", "--"}, filePaths...)...); err != nil {
						return fi.ActionResult{Flags: fi.Persist}, err
					}
				}
				vimEcho(ctx, h, fmt.Sprintf("goda-fi git: restored %d item(s)", total))
				return fi.ActionResult{Flags: fi.Persist | fi.RefreshItems}, nil
			},
		},
		"open": {
			Description: "ファイル (ハンク行) を開く",
			Run:         openFile,
		},
		"edit": {
			Description: "ファイル (ハンク行) を開く",
			Run:         openFile,
		},
	}
}

func readPreviewLines(path string, maxBytes int64, maxLines int) ([]string, error) {
	f, err := os.Open(path)
	if err != nil {
		return nil, err
	}
	defer f.Close()

	data, err := io.ReadAll(io.LimitReader(f, maxBytes+1))
	if err != nil {
		return nil, err
	}
	truncatedBySize := int64(len(data)) > maxBytes
	if truncatedBySize {
		data = data[:maxBytes]
	}
	if bytes.IndexByte(data, 0) >= 0 {
		return []string{"(binary file)"}, nil
	}
	lines := strings.Split(strings.ReplaceAll(string(data), "\r\n", "\n"), "\n")
	if len(lines) > maxLines {
		lines = append(lines[:maxLines], "... (truncated)")
	} else if truncatedBySize {
		lines = append(lines, "... (truncated)")
	}
	return lines, nil
}

func (*gitStatusKind) Preview(ctx context.Context, _ sdk.Host, a fi.PreviewArgs) (*fi.Previewer, error) {
	d, ok := decodeStatusData(a.Item)
	if !ok {
		return nil, nil
	}
	if d.Clean {
		var sections []string
		if out, err := runGit(ctx, d.Root, "status", "-sb"); err == nil && strings.TrimSpace(out) != "" {
			sections = append(sections, "=== Status ===\n"+strings.TrimRight(out, "\n"))
		}
		if out, err := runGit(ctx, d.Root, "log", "-n", "15", "--graph", "--oneline", "--decorate"); err == nil && strings.TrimSpace(out) != "" {
			sections = append(sections, "=== Recent Commits ===\n"+strings.TrimRight(out, "\n"))
		}
		if len(sections) == 0 {
			sections = []string{"(working tree clean)"}
		}
		return &fi.Previewer{
			Kind:     "nofile",
			Contents: strings.Split(strings.Join(sections, "\n\n"), "\n"),
			Filetype: "git",
		}, nil
	}
	if d.IsHunk {
		label := "=== Unstaged Hunk ==="
		if d.Staged {
			label = "=== Staged Hunk ==="
		}
		lines := append([]string{label}, strings.Split(strings.TrimRight(d.Patch, "\n"), "\n")...)
		return &fi.Previewer{
			Kind:     "nofile",
			Contents: lines,
			Filetype: "diff",
		}, nil
	}
	if d.XY == "??" {
		full := filepath.Join(d.Root, d.Path)
		lines, err := readPreviewLines(full, 32*1024, 120)
		if err != nil {
			return &fi.Previewer{Kind: "nofile", Contents: []string{"(unreadable untracked file)"}}, nil
		}
		return &fi.Previewer{
			Kind:     "nofile",
			Contents: append([]string{"=== Untracked: " + d.Path + " ==="}, lines...),
		}, nil
	}

	var sections []string
	if len(d.XY) == 2 && d.XY[0] != ' ' {
		if out, err := runGit(ctx, d.Root, "diff", "--cached", "--no-color", "--", d.Path); err == nil && strings.TrimSpace(out) != "" {
			sections = append(sections, "=== Staged Diff ===\n"+strings.TrimRight(out, "\n"))
		}
	}
	if len(d.XY) == 2 && d.XY[1] != ' ' {
		if out, err := runGit(ctx, d.Root, "diff", "--no-color", "--", d.Path); err == nil && strings.TrimSpace(out) != "" {
			sections = append(sections, "=== Unstaged Diff ===\n"+strings.TrimRight(out, "\n"))
		}
	}
	if len(sections) == 0 {
		sections = []string{"(no diff output)"}
	}
	return &fi.Previewer{
		Kind:     "nofile",
		Contents: strings.Split(strings.Join(sections, "\n\n"), "\n"),
		Filetype: "diff",
	}, nil
}

// ----------------------------------------------------------------------------
// Source & Kind: gitbranch
// ----------------------------------------------------------------------------

type gitBranchSource struct{}

func newGitBranchSource() *gitBranchSource { return &gitBranchSource{} }
func (*gitBranchSource) Name() string      { return "gitbranch" }
func (*gitBranchSource) Kind() string      { return "gitbranch" }

func (*gitBranchSource) Gather(ctx context.Context, _ sdk.Host, a fi.GatherArgs, emit func([]fi.Item) error) error {
	cwd := a.Context.Path
	if cwd == "" {
		var err error
		cwd, err = os.Getwd()
		if err != nil {
			return err
		}
	}
	root, err := gitRepoRoot(ctx, cwd)
	if err != nil {
		return err
	}

	out, err := runGit(ctx, root, "branch", "--format=%(HEAD)\t%(refname:short)\t%(subject)")
	if err != nil {
		return err
	}

	var items []fi.Item
	for _, line := range strings.Split(strings.TrimRight(out, "\n"), "\n") {
		if line == "" {
			continue
		}
		parts := strings.SplitN(line, "\t", 3)
		if len(parts) < 2 {
			continue
		}
		head := parts[0]
		branch := parts[1]
		subject := ""
		if len(parts) == 3 {
			subject = parts[2]
		}
		current := head == "*"
		prefix := "  "
		if current {
			prefix = "* "
		}
		display := fmt.Sprintf("%s%-28s %s", prefix, branch, subject)
		var hls []fi.Highlight
		if current {
			hls = append(hls, fi.Highlight{
				Name:    "goda_fi_gitbranch_current",
				HlGroup: "DiffAdd",
				Col:     1,
				Width:   len(prefix) + len(branch),
			})
		}
		items = append(items, fi.Item{
			Word:    branch,
			Display: display,
			Kind:    "gitbranch",
			Action: gitBranchActionData{
				Root:    root,
				Branch:  branch,
				Current: current,
			},
			Highlights: hls,
		})
	}
	return emit(items)
}

type gitBranchKind struct{}

func newGitBranchKind() *gitBranchKind { return &gitBranchKind{} }
func (*gitBranchKind) Name() string    { return "gitbranch" }

func decodeBranchData(item fi.Item) (gitBranchActionData, bool) {
	if d, ok := item.Action.(gitBranchActionData); ok {
		return d, true
	}
	m, ok := item.Action.(map[string]any)
	if !ok {
		return gitBranchActionData{}, false
	}
	d := gitBranchActionData{}
	d.Root, _ = m["root"].(string)
	d.Branch, _ = m["branch"].(string)
	d.Current, _ = m["current"].(bool)
	return d, d.Branch != ""
}

func (*gitBranchKind) Actions() map[string]fi.Action {
	return map[string]fi.Action{
		"switch": {
			Description: "選択ブランチへ切り替える (git switch)",
			Run: func(ctx context.Context, h sdk.Host, a fi.ActionArgs) (fi.ActionResult, error) {
				if len(a.Items) == 0 {
					return fi.ActionResult{Flags: fi.Persist}, nil
				}
				d, ok := decodeBranchData(a.Items[0])
				if !ok || d.Current {
					return fi.ActionResult{Flags: fi.Persist}, nil
				}
				if _, err := runGit(ctx, d.Root, "switch", d.Branch); err != nil {
					return fi.ActionResult{Flags: fi.Persist}, err
				}
				vimEcho(ctx, h, "goda-fi git: switched to "+d.Branch)
				return fi.ActionResult{Flags: fi.Persist | fi.RefreshItems}, nil
			},
		},
		"create": {
			Description: "新しいブランチを作成して切り替える (git switch -c)",
			Run: func(ctx context.Context, h sdk.Host, a fi.ActionArgs) (fi.ActionResult, error) {
				root, err := resolveRepoRoot(ctx, a.Items, a.Context.Path)
				if err != nil {
					return fi.ActionResult{Flags: fi.Persist}, err
				}
				name, err := vimInput(ctx, h, "New branch name: ")
				if err != nil || name == "" {
					return fi.ActionResult{Flags: fi.Persist}, nil
				}
				if _, err := runGit(ctx, root, "switch", "-c", name); err != nil {
					return fi.ActionResult{Flags: fi.Persist}, err
				}
				vimEcho(ctx, h, "goda-fi git: created & switched to "+name)
				return fi.ActionResult{Flags: fi.Persist | fi.RefreshItems}, nil
			},
		},
		"delete": {
			Description: "選択ブランチを削除する (git branch -d)",
			Run: func(ctx context.Context, h sdk.Host, a fi.ActionArgs) (fi.ActionResult, error) {
				if len(a.Items) == 0 {
					return fi.ActionResult{Flags: fi.Persist}, nil
				}
				d, ok := decodeBranchData(a.Items[0])
				if !ok || d.Current {
					vimEcho(ctx, h, "goda-fi git: cannot delete current branch")
					return fi.ActionResult{Flags: fi.Persist}, nil
				}
				ans, err := vimInput(ctx, h, fmt.Sprintf("Delete branch '%s'? [y/N]: ", d.Branch))
				if err != nil || (ans != "y" && ans != "Y") {
					return fi.ActionResult{Flags: fi.Persist}, nil
				}
				if _, err := runGit(ctx, d.Root, "branch", "-d", d.Branch); err != nil {
					return fi.ActionResult{Flags: fi.Persist}, err
				}
				vimEcho(ctx, h, "goda-fi git: deleted branch "+d.Branch)
				return fi.ActionResult{Flags: fi.Persist | fi.RefreshItems}, nil
			},
		},
	}
}

func (*gitBranchKind) Preview(ctx context.Context, _ sdk.Host, a fi.PreviewArgs) (*fi.Previewer, error) {
	d, ok := decodeBranchData(a.Item)
	if !ok {
		return nil, nil
	}
	out, err := runGit(ctx, d.Root, "log", "-n", "20", "--graph", "--oneline", "--decorate", d.Branch)
	if err != nil {
		return &fi.Previewer{Kind: "nofile", Contents: []string{err.Error()}}, nil
	}
	return &fi.Previewer{
		Kind:     "nofile",
		Contents: strings.Split(strings.TrimRight(out, "\n"), "\n"),
		Filetype: "git",
	}, nil
}
