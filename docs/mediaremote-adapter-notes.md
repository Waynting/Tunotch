# mediaremote-adapter：現況與待辦

最後更新 2026-12-27。前一版（2026-12-26）列的工作大多已在分支 `upgrade-mediaremote-adapter` 做完，這份只留現況與還沒做的事。

## 現況

| 項目 | 值 |
| --- | --- |
| Tunotch 用的套件 | `https://github.com/Waynting/mediaremote-adapter`，分支 `tunotch` |
| 釘住的版本 | `79633b0a9c09a0bc8fb358b25dde6790b36fa789` |
| 分支內容 | `ejbills/mediaremote-adapter` master（`7d5b6cc`）＋下面兩個 commit |
| 上游 | `ejbills/mediaremote-adapter`（fork 自 `ungive/mediaremote-adapter`），BSD-3-Clause，issues 關閉，只能用 PR 溝通 |

`tunotch` 分支比上游多的兩個 commit：

1. `82501a7`：上游 PR #9（netliam，「Don't let an old listener's exit clear its replacement」）原樣 cherry-pick。termination handler 先比對是不是目前追蹤的行程，舊 listener 晚結束時不會把新的清掉。
2. `79633b0`：拿掉 `eventCount != 0` 這個條件。有了上面的比對，主動停止與每 100 個事件的重啟都不會走到這裡，所以 listener 在第一個事件之前就死掉也會通知 `onListenerTerminated`。

## 已經做掉的

- **空轉計時器**：升級後消失（上游 `62a39cf`）。新的 framework 裡沒有 `playbackTimer`／`onPlaybackTimeUpdate` 符號。
- **實際出貨的是哪一份**：查清楚了，是提交進 git 的預編譯 `Tunotch/Resources/Adapters/MediaRemoteAdapter.framework`。SPM 編出來的那份只拿來連結，沒有被嵌入；`run.pl` 卻來自 SPM 資源包。也就是說以前改 SPM 版本只會換掉 `run.pl`，動態庫永遠是舊的。現在預編譯那份已刪除，pbxproj 的 Embed Frameworks 直接嵌入 SPM 產物，兩者一定同版。
- **`MediaController(bundleIdentifier:)` 被移除**：舊的過濾只會「目前的播放器符合就回傳，否則什麼都不回」，從來查不到別的播放器。`MusicManager.fetchTrackInfo(for:)` 改成取目前狀態後自己比對 `bundleIdentifier`，行為相同；`scheduleNowPlayingTransitionRecovery` 原本連查兩次，現在一次。
- **`payload.artwork` 變成儲存屬性**：解碼在套件的背景執行緒、每個事件一次。Tunotch 這邊不會再重複解碼，只改了註解。`artworkDataBase64` 還在。
- **`currentElapsedTime` 暫停時不再往前推**：`MusicManager.apply(_:)` 直接用回報的位置，不需要改。
- **listener 意外結束後沒人重啟**：`MusicManager` 現在會重啟，間隔 1、2、5、15、60 秒，連續失敗就放棄；穩定跑過 3 分鐘後重新計算（`ListenerRestartSchedule`，測試在 `Tests/PowerTimingTests.swift`）。

## 還沒做的

1. **實機驗證**。只做過編譯、`Tests/run.zsh`、Debug 與 Release build，以及直接用包進 app 的 `run.pl` 載入新的 framework 跑 `get`／`loop`。下面這些要人實際操作：
   - 播放、暫停、切歌、拖進度條、切換播放器（Spotify ↔ Apple Music ↔ 瀏覽器）、播放中直接關掉播放器。
   - `top -pid <pid> -stats pid,cpu,idlew`：確認播放中每秒 4 次的喚醒消失。
   - `pgrep -fl run.pl`：平時只有一個 `… loop`；對瀏覽器按播放／下一首時不再多出短命的行程。
   - `kill` 掉 `… loop` 行程，約 1 秒後應該出現新的，島繼續更新。
2. **上游 PR #9 合併後**：把 `tunotch` 分支 rebase 到上游 master，只剩 `79633b0`。那個 commit 依賴 #9，等 #9 合併再提給上游。
3. **每 100 個事件重啟一次 listener**（`restartThreshold = 100`）：重啟有 0.2 秒空窗，這段時間的事件會漏掉。上游已改成先送出第 100 個事件再重啟。這個重啟是否還有必要，值得在 PR 裡問維護者；Tunotch 這邊靠 `scheduleNowPlayingTransitionRecovery` 與暫停時的掃描補回來。

## 相關規則

- `CLAUDE.md`：私有框架（MediaRemote）的使用要隔離在 manager／adapter 後面，任何私有 API 或 entitlement 變動要明講。這次沒有新增私有 API 或 entitlement。
- 對上游檔案的改動要小，並註明上游原本的樣子。
- 使用者看得到的變動要在 `CHANGELOG.md` 的 **Unreleased** 加一行。
