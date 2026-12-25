import SwiftUI
import CoreNFC
import UIKit

struct ContentView: View {
    @EnvironmentObject var reader: NFCReader
    @State private var showAdd = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color.white.ignoresSafeArea()

                if reader.history.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "wave.3.right")
                            .font(.system(size: 44, weight: .light))
                            .foregroundStyle(.gray.opacity(0.6))
                        Text("还没有录过卡")
                            .font(.headline)
                            .foregroundStyle(.gray)
                        Text("点右上角 ＋ 开始录门禁卡")
                            .font(.subheadline)
                            .foregroundStyle(.gray.opacity(0.8))
                    }
                } else {
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            ForEach(reader.history) { rec in
                                historyRow(rec)
                                    .contextMenu {
                                        Button(role: .destructive) {
                                            reader.history = CardStore.remove(id: rec.id)
                                            if reader.last?.id == rec.id { reader.last = nil }
                                        } label: {
                                            Label("删除", systemImage: "trash")
                                        }
                                    }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 24)
                    }
                }
            }
            .navigationTitle("门禁卡")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showAdd = true
                    } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 20, weight: .semibold))
                    }
                    .accessibilityLabel("添加门禁卡")
                }
            }
            .sheet(isPresented: $showAdd) {
                AddCardSheet()
            }
        }
        .preferredColorScheme(.light)
    }

    private func historyRow(_ rec: CardRecord) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(rec.uid.isEmpty ? "（无 UID）" : rec.uid)
                    .font(.system(size: 18, weight: .semibold, design: .monospaced))
                Spacer()
                Text(rec.cloneable ? "可克隆" : "难克隆")
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background((rec.cloneable ? Color.green : Color.orange).opacity(0.12), in: Capsule())
                    .foregroundStyle(rec.cloneable ? Color.green : Color.orange)
            }
            Text(rec.tech)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(rec.date.formatted(date: .abbreviated, time: .shortened))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.gray.opacity(0.18), lineWidth: 1))
    }
}

// MARK: - 底部抽屉：录卡（仿“钱包·添加到钱包”样式）

struct AddCardSheet: View {
    @EnvironmentObject var reader: NFCReader
    @Environment(\.dismiss) private var dismiss
    @State private var stage: Stage = .idle

    enum Stage {
        case idle
        case scanning
        case success(CardRecord)
        case failed(String)
    }

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()

            switch stage {
            case .idle: idleView
            case .scanning: scanningView
            case .success(let rec): successView(rec)
            case .failed(let msg): failedView(msg)
            }
        }
        .overlay(alignment: .topTrailing) {
            Button {
                if isScanning { reader.cancel() }
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(.gray)
                    .frame(width: 32, height: 32)
                    .background(Color(.systemGray5), in: Circle())
            }
            .padding(.top, 16)
            .padding(.trailing, 16)
            .accessibilityLabel("关闭")
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        .interactiveDismissDisabled(isScanning)
        .onChange(of: reader.scanning) { scanning in
            guard !scanning else { return }
            switch reader.status {
            case "读取完成":
                if let rec = reader.last { stage = .success(rec) }
            case "读卡中断":
                stage = .failed(reader.errorText ?? "读卡中断")
            default:
                if isScanning { stage = .idle }
            }
        }
        .onChange(of: reader.errorText) { err in
            if isScanning, let err = err, !err.isEmpty {
                stage = .failed(err)
            }
        }
    }

    private var isScanning: Bool {
        if case .scanning = stage { return true }
        return false
    }

    // MARK: 初始页

    private var idleView: some View {
        ScrollView {
            VStack(spacing: 0) {
                Text("录入门禁卡")
                    .font(.system(size: 32, weight: .bold))
                    .padding(.top, 70)

                Text("集中一处，把实体门禁卡的卡号录进手机。")
                    .font(.system(size: 17))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
                    .padding(.top, 12)

                VStack(alignment: .leading, spacing: 12) {
                    Text("录入方式")
                        .font(.system(size: 24, weight: .bold))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 34)

                    VStack(spacing: 0) {
                        HStack(spacing: 14) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color.blue)
                                    .frame(width: 34, height: 34)
                                Image(systemName: "wave.3.right")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(.white)
                            }
                            Text("NFC 门禁卡（IC 卡）")
                                .font(.system(size: 17))
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Color(.systemGray3))
                        }
                        .padding(.horizontal, 16)
                        .frame(height: 58)
                    }
                    .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 12))
                }
                .padding(.horizontal, 20)

                Spacer(minLength: 40)

                Button {
                    stage = .scanning
                    reader.errorText = nil
                    reader.begin()
                } label: {
                    Text("现在开始")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.blue, in: RoundedRectangle(cornerRadius: 14))
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 36)
            }
            .frame(minHeight: UIScreen.main.bounds.height - 140)
        }
    }

    // MARK: 等待贴卡

    private var scanningView: some View {
        VStack(spacing: 16) {
            Spacer()
            ProgressView()
                .scaleEffect(1.5)
            Text("等待贴卡…")
                .font(.system(size: 26, weight: .bold))
            Text("把门禁卡贴在 iPhone 背面顶部")
                .font(.system(size: 16))
                .foregroundStyle(.secondary)
            Spacer()
            Button {
                reader.cancel()
                stage = .idle
            } label: {
                Text("取消")
                    .font(.system(size: 17, weight: .medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 14))
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 36)
        }
    }

    // MARK: 成功

    private func successView(_ rec: CardRecord) -> some View {
        VStack(spacing: 0) {
            Spacer()
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 64))
                .foregroundStyle(.green)
            Text("成功")
                .font(.system(size: 32, weight: .bold))
                .padding(.top, 16)

            VStack(spacing: 6) {
                Text(rec.uid.isEmpty ? "（无 UID）" : rec.uid)
                    .font(.system(size: 22, weight: .semibold, design: .monospaced))
                Text(rec.tech)
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
                Text(rec.cloneable ? "可克隆到贴纸，实现一碰开" : "加密/高安全卡，克隆难度大")
                    .font(.system(size: 14))
                    .foregroundStyle(rec.cloneable ? .green : .orange)
            }
            .padding(.vertical, 18)
            .padding(.horizontal, 24)
            .frame(maxWidth: .infinity)
            .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 14))
            .padding(.horizontal, 20)
            .padding(.top, 24)

            Spacer()

            Button {
                dismiss()
            } label: {
                Text("完成")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.blue, in: RoundedRectangle(cornerRadius: 14))
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 36)
        }
    }

    // MARK: 失败

    private func failedView(_ msg: String) -> some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "xmark.octagon.fill")
                .font(.system(size: 54))
                .foregroundStyle(.red)
            Text("失败")
                .font(.system(size: 30, weight: .bold))
            Text(msg)
                .font(.system(size: 14))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)

            Spacer()

            Button {
                stage = .scanning
                reader.errorText = nil
                reader.begin()
            } label: {
                Text("重试")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.blue, in: RoundedRectangle(cornerRadius: 14))
            }
            .padding(.horizontal, 20)

            Button {
                dismiss()
            } label: {
                Text("完成")
                    .font(.system(size: 17, weight: .medium))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(Color(.systemGray6), in: RoundedRectangle(cornerRadius: 14))
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 36)
        }
    }
}
