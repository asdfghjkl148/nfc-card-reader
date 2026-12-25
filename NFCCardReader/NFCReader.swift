import Foundation
import CoreNFC

/// 用 iPhone 的 NFC 贴卡，读出卡型与卡号（UID）
final class NFCReader: NSObject, ObservableObject, NFCTagReaderSessionDelegate {

    @Published var scanning = false
    @Published var status = ""
    @Published var errorText: String?
    @Published var last: CardRecord?
    @Published var history: [CardRecord] = CardStore.load()

    private var session: NFCTagReaderSession?
    private var finishedOk = false

    static var isAvailable: Bool { NFCTagReaderSession.readingAvailable }

    func begin() {
        guard !scanning else { return }
        errorText = nil
        finishedOk = false
        DispatchQueue.main.async {
            guard NFCTagReaderSession.readingAvailable else {
                self.errorText = "NFC 读卡不可用：这台设备不支持，或者这个 App 的签名没有带上 NFC 权限（entitlement: com.apple.developer.nfc.readersession.formats）。"
                return
            }
            guard let s = NFCTagReaderSession(pollingOption: [.iso14443, .iso15693, .iso18092], delegate: self, queue: nil) else {
                self.errorText = "无法创建 NFC 会话"
                return
            }
            self.session = s
            s.alertMessage = "把门禁卡贴在手机背面顶部"
            s.begin()
            self.scanning = true
            self.status = "等待贴卡…"
        }
    }

    func cancel() {
        session?.invalidate()
        session = nil
        DispatchQueue.main.async {
            self.scanning = false
            self.status = "已取消"
        }
    }

    // MARK: - NFCTagReaderSessionDelegate

    func tagReaderSessionDidBecomeActive(_ session: NFCTagReaderSession) {}

    func tagReaderSession(_ session: NFCTagReaderSession, didInvalidateWithError error: Error) {
        self.session = nil
        DispatchQueue.main.async {
            self.scanning = false
            let ok = self.finishedOk
            self.finishedOk = false
            if ok { self.status = "读取完成"; return }
            if let e = error as? NFCReaderError {
                if e.code == .readerSessionInvalidationErrorUserCanceled {
                    self.status = "已取消"
                } else if e.code == .readerSessionInvalidationErrorFirstNDEFTagRead {
                    self.status = "读取完成"
                } else {
                    self.errorText = "读卡中断：\(error.localizedDescription)（code \(e.code.rawValue)）"
                    self.status = "读卡中断"
                }
            } else {
                self.errorText = "读卡中断：\(error.localizedDescription)"
                self.status = "读卡中断"
            }
        }
    }

    func tagReaderSession(_ session: NFCTagReaderSession, didDetect tags: [NFCTag]) {
        if tags.count > 1 {
            session.alertMessage = "检测到多张卡，请只贴一张"
            DispatchQueue.global().asyncAfter(deadline: .now() + 0.5) { session.restartPolling() }
            return
        }
        guard let tag = tags.first else { return }
        session.connect(to: tag) { [weak self] error in
            guard let self = self else { return }
            if let error = error {
                session.invalidate(errorMessage: "连接失败：\(error.localizedDescription)")
                DispatchQueue.main.async {
                    self.errorText = "连接失败：\(error.localizedDescription)"
                    self.scanning = false
                }
                return
            }
            self.handle(tag: tag, session: session)
        }
    }

    // MARK: - 解析各类型卡

    private func handle(tag: NFCTag, session: NFCTagReaderSession) {
        switch tag {
        case .miFare(let m):
            var tech = "MIFARE 卡"
            var cloneable = true
            var verdict = ""
            let details0: [String]
            switch m.mifareFamily {
            case .ultralight:
                tech = "MIFARE Ultralight / NTAG"
                verdict = "大概率可克隆：把上面的 UID 写入 CUID/UID 贴纸（或可写 UID 的 NTAG），贴在手机壳背面，拿手机一碰就能开（前提：门禁只验卡号 UID、不加密）。"
            case .plus:
                tech = "MIFARE Plus（加密）"
                cloneable = false
                verdict = "加密卡（MIFARE Plus）：克隆 UID 通常无效，需要整卡数据复制，普通贴纸搞不定。"
            case .desfire:
                tech = "MIFARE DESFire（加密）"
                cloneable = false
                verdict = "高安全加密卡（DESFire）：基本无法克隆。"
            default:
                tech = "MIFARE Classic / M1（最常见门禁卡）"
                verdict = "大概率可克隆：把上面的 UID 写入 CUID/UID 贴纸（4 字节 UID 最合适），贴在手机壳背面，拿手机一碰就能开（前提：门禁只验卡号 UID、不加密）。"
            }
            var details: [String] = []
            if let hb = m.historicalBytes { details.append("Historical: \(hb.hexSpaced)") }
            details.append(m.mifareFamily == .unknown ? "family: 未识别（一般为 MIFARE Classic）" : "family: \(tech)")
            details0 = details
            readNDEFIfAny(tag: m) { [weak self] ndef in
                var ds = details0
                if let n = ndef { ds.append("NDEF: \(n)") }
                self?.finish(session: session, tech: tech, uid: m.identifier, details: ds, verdict: verdict, cloneable: cloneable)
            }

        case .iso7816(let t):
            var details: [String] = []
            if let hb = t.historicalBytes { details.append("Historical: \(hb.hexSpaced)") }
            readNDEFIfAny(tag: t) { [weak self] ndef in
                var ds = details
                if let n = ndef { ds.append("NDEF: \(n)") }
                self?.finish(session: session, tech: "ISO 7816（CPU 卡 / 加密 IC 卡）", uid: t.identifier, details: ds,
                            verdict: "安全芯片卡（类似银行卡结构，很多高安全门禁是这种）：基本上无法克隆。", cloneable: false)
            }

        case .iso15693(let t):
            var details = ["厂商代码: \(t.icManufacturerCode)", "序列号: \(t.icSerialNumber.hexSpaced)"]
            readNDEFIfAny(tag: t) { [weak self] ndef in
                if let n = ndef { details.append("NDEF: \(n)") }
                self?.finish(session: session, tech: "ISO 15693（13.56MHz 高频卡）", uid: t.identifier, details: details,
                            verdict: "视门禁是否加密而定：常见于门禁、图书标签。可先试 UID 克隆贴纸；如果门禁校验加密数据则克隆无效。", cloneable: true)
            }

        case .feliCa(let t):
            self.finish(session: session, tech: "FeliCa", uid: t.currentIDm,
                        details: ["SystemCode: \(t.currentSystemCode.hexSpaced)"],
                        verdict: "FeliCa（交通卡类），门禁里少见，基本无法克隆。", cloneable: false)

        case .iso18092:
            self.finish(session: session, tech: "ISO 18092 (NFC-DEP)", uid: Data(), details: [],
                        verdict: "NFC-DEP 设备模式，不是普通门禁卡。", cloneable: false)

        @unknown default:
            session.invalidate(errorMessage: "不支持的标签类型")
            DispatchQueue.main.async {
                self.errorText = "不支持的标签类型"
                self.scanning = false
            }
        }
    }

    private func readNDEFIfAny(tag: NFCNDEFTag, completion: @escaping (String?) -> Void) {
        tag.queryNDEFStatus { status, _, err in
            guard err == nil, status != .notSupported else { completion(nil); return }
            tag.readNDEF { msg, _ in
                guard let msg = msg, !msg.records.isEmpty else { completion(nil); return }
                var out: [String] = []
                for rec in msg.records {
                    if rec.typeNameFormat == .nfcWellKnown, let type = String(data: rec.type, encoding: .utf8) {
                        if type == "T", let first = rec.payload.first {
                            let langLen = Int(first & 0x3F)
                            if rec.payload.count > 1 + langLen {
                                out.append("文本「\(String(decoding: rec.payload.dropFirst(1 + langLen), as: UTF8.self))」")
                            }
                        } else if type == "U", let first = rec.payload.first {
                            let prefixes: [UInt8: String] = [0x00: "", 0x01: "http://www.", 0x02: "https://www.", 0x03: "http://", 0x04: "https://", 0x05: "tel:", 0x06: "mailto:"]
                            let uri = (prefixes[first] ?? "") + String(decoding: rec.payload.dropFirst(), as: UTF8.self)
                            out.append("网址 \(uri)")
                        } else {
                            out.append("记录 \(rec.payload.prefix(16).hexUpper)")
                        }
                    } else {
                        out.append("记录 \(rec.payload.prefix(16).hexUpper)")
                    }
                }
                completion(out.isEmpty ? nil : out.joined(separator: "；"))
            }
        }
    }

    private func finish(session: NFCTagReaderSession, tech: String, uid: Data, details: [String], verdict: String, cloneable: Bool) {
        let rec = CardRecord(id: UUID(), date: Date(), tech: tech, uid: uid.hexUpper, uidBytes: uid.hexSpaced,
                             details: details, verdict: verdict, cloneable: cloneable)
        finishedOk = true
        session.alertMessage = "已读取"
        session.invalidate()
        DispatchQueue.main.async {
            self.last = rec
            self.history = CardStore.add(rec)
            self.scanning = false
            self.status = "读取完成"
        }
    }
}