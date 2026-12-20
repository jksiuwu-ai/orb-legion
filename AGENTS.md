# Orb Legion — Agent Development Rules

## 1. 工作流程與 Milestone 紀律
- **每次只做一個 Milestone**：嚴格按照核准的 Milestone 次序推進（M1 → M2 → M3 → M4），未經使用者驗收並明確指示進入下一階段前，不得跨 Milestone 預先實作後續功能。
- **完成後必須執行專案檢查 Error**：每次完成實作或修改後，必須透過 Godot MCP（`run_project`、`get_debug_output`、`stop_project`）實際啟動專案檢查編譯與執行期狀態，確認零 Error 後才可交付。
- **標準完工報告格式**：每次完成任務後，必須清楚報告：
  1. 新增或修改了哪些檔案；
  2. Godot MCP 執行與除錯輸出檢查結果；
  3. 如何手動測試與驗收該階段功能。

## 2. 程式碼與架構限制
- **唔好寫巨型 Script**：遵循單一職責原則（SRP），將靜態資料（`Resource`）、純邏輯（如 `OrbGridModel`、`LaneCombatManager`）與顯示（UI / 3D Visual）分開，保持每個 `.gd` 檔案精簡清晰。
- **嚴守技術規格**：
  - 使用 Godot 4.x 與 GDScript，禁止使用 C#。
  - Renderer 使用 `GL Compatibility`，禁止使用昂貴 post-processing 或即時陰影（角色陰影一律用腳底半透明圓形假影）。
  - 基準解像度為橫版 `1280x720`，同時支援 Mouse 與 Touch；UI 必須使用 Anchors 與 Containers，不得 hardcode 到只適合單一解像度。
- **邏輯與外觀解耦**：單位戰鬥邏輯不得綁死 Placeholder 外觀（CapsuleMesh + Label3D），確保日後可無痛切換為 `Sprite3D`（Y-Billboard、腳底 Pivot、`Alpha Cut = Discard`）。

## 3. 檔案與外部資源安全規範
- **唔好未經批准加 Plugin 或下載素材**：不得自行下載圖片、字型、音效、第三方套件或安裝任何 Godot Plugin / Addon；MVP 美術全部使用內建色塊、圓形、Capsule 與文字標籤。
- **唔好隨便刪除或改名檔案**：未經使用者明確批准，不得隨意刪除、改名或搬移既有檔案，避免破壞 Godot `.tscn` / `.tres` 參照與 UID。
