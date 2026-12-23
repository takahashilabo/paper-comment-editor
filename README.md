# 論文コメントエディタ（Mac アプリ）

学生の論文・レジュメ（DOCX）を左に、指導コメント（Markdown）を右に表示して書くための Mac アプリ。

- 左: Word から書き出した PDF（Word そのままの見た目）／DOCX 抽出テキスト（段落番号つき）
- 右: Markdown エディタ。段落番号クリックで `[P12]` 参照、文を選択して ⌘⇧Q で引用を挿入
- DOCX → PDF 変換: Microsoft Word（なければ LibreOffice）
- 一次チェック: ログイン済みの `claude -p`（API キー不要）。`policy.md` の指導方針を自動で反映

## ビルドと起動
```
./build_app.sh        # 論文コメントエディタ.app ができる（Xcode 不要、swiftc のみ）
open 論文コメントエディタ.app
```
アプリはこのフォルダを参照して動く（フォルダを移動したら再ビルド）。`policy.md` を編集すれば次回の一次チェックから反映される。

## 構成
- `app/main.swift` … WKWebView のネイティブラッパー（`serve.py` を起動・終了）
- `serve.py` … ローカル専用（127.0.0.1）サーバー。ページ配信、`/convert`、`/claude`
- `docx2pdf` … Word / LibreOffice で PDF 化
- `index.html` … 画面（mammoth.js を内包）
- `policy.md` … 指導方針（一次チェックのプロンプトに追記される）

初回の Word 変換時、`work/` フォルダへのアクセス許可ダイアログが出る。
