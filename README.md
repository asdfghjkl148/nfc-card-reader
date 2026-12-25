# NFC 读卡器（iOS）

用 iPhone 的 NFC 贴一下门禁卡/标签，读出卡型与卡号（UID），判断能否通过「CUID/UID 贴纸」实现手机一碰开门。

- iPhone 不能模拟门禁卡（苹果不开放 HCE），本工具只做识别。
- 锁屏小组件（iOS 16+）：点一下小组件直接打开 App 开始读卡（`nfcreader://scan`）。

构建：push 到 main，GitHub Actions 自动出未签名 IPA（`NFCCardReader-unsigned.ipa`）。
