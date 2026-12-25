import SwiftUI
import CoreNFC
import UIKit

struct ContentView: View {
    @EnvironmentObject var reader: NFCReader
    @State private var copied = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    header

                    Button {
                        reader.begin()
                    } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "wave.3.right")
                            Text(reader.scanning ? "正在读卡…" : "开始读卡（贴一下门禁卡）")
                                .fontWeight(.semibold)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(reader.scanning)

                    if reader.scanning {
                        HStack(spacing: 8) {
                            ProgressView()
                            Text(reader.status).foregroundStyle(.secondary)
                            Spacer()
                            Button("取消") { reader.cancel() }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                        }
                    }

                    if let err = reader.errorText {
                        Text(err)
                            .font(.footnote)
                            .foregroundStyle(.red)
                            .padding(10)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(Color.red.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                    }

                    if let rec = reader.last {
                        resultCard(rec)
                    }

                    if !reader.history.isEmpty {
                        historySection
                    }

                    footer
                }
                .padding(16)
            }
            .navigationTitle("NFC 读卡器")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Circle()
                    .fill(NFCReader.isAvailable ? Color.green : Color.orange)
                    .frame(width: 8, height: 8)
                Text(NFCReader.isAvailable ? "NFC 读卡可用" : "NFC 读卡不可用")
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            Text("把门禁卡贴在 iPhone 背面顶部，读出卡型与卡号（UID）。")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private func resultCard(_ rec: CardRecord) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: rec.cloneable ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(rec.cloneable ? .green : .orange)
                Text(rec.cloneable ? "可能可以“一碰开”" : "克隆难度大")
                    .font(.headline)
                Spacer()
                Text(rec.date, style: .time)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            if !rec.uid.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("卡号 UID（\(rec.uid.count / 2) 字节）")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(rec.uid)
                        .font(.system(size: 26, weight: .bold, design: .monospaced))
                        .textSelection(.enabled)
                    Text(rec.uidBytes)
                        .font(.system(.footnote, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }

                Button {
                    UIPasteboard.general.string = rec.uid
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { copied = false }
                } label: {
                    Label(copied ? "已复制" : "复制 UID", systemImage: copied ? "checkmark" : "doc.on.doc")
                        .font(.footnote)
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }

            Divider()

            VStack(alignment: .leading, spacing: 4) {
                Text("卡型：\(rec.tech)")
                    .font(.subheadline.weight(.medium))
                ForEach(rec.details, id: \.self) { d in
                    Text(d)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
            }

            Text(rec.verdict)
                .font(.footnote)
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background((rec.cloneable ? Color.green : Color.orange).opacity(0.10), in: RoundedRectangle(cornerRadius: 10))
        }
        .padding(14)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 14))
    }

    private var historySection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("读取记录")
                .font(.headline)
            ForEach(reader.history) { rec in
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(rec.uid.isEmpty ? "（无 UID）" : rec.uid)
                            .font(.system(.subheadline, design: .monospaced))
                        Text("\(rec.tech) · \(rec.date.formatted(date: .abbreviated, time: .shortened))")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button(role: .destructive) {
                        reader.history = CardStore.remove(id: rec.id)
                        if reader.last?.id == rec.id { reader.last = nil }
                    } label: {
                        Image(systemName: "trash")
                    }
                    .buttonStyle(.borderless)
                }
                .padding(10)
                .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 10))
            }
        }
    }

    private var footer: some View {
        Text("说明：iPhone 不能模拟门禁卡，本工具只负责识别卡型与卡号。判断为可克隆后，需要用 CUID/UID 贴纸（或可改 UID 的卡）把上面的 UID 写进去，贴在手机壳背面，就能拿手机“碰一下”开门。")
            .font(.caption)
            .foregroundStyle(.secondary)
    }
}