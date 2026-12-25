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

// MARK: - 底部抽屉：录卡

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
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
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

    // 初始：一个「现在开始」按钮
    private var idleView: some View {
        VStack(spacing: 16) {
            Text("录入门禁卡")
                .font(.title2.weight(.bold))
                .padding(.top, 34)
            Text("点下面的按钮，然后把实体门禁卡贴在 iPhone 背面顶部")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)

            Spacer()

            Button {
                stage = .scanning
                reader.errorText = nil
                reader.begin()
            } label: {
                Text("现在开始")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 14))
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 22)
        }
    }

    private var scanningView: some View {
        VStack(spacing: 16) {
            Spacer()
            ProgressView()
                .scaleEffect(1.4)
            Text("等待贴卡…")
                .font(.title3.weight(.semibold))
            Text("把门禁卡贴在 iPhone 背面顶部")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Button {
                reader.cancel()
                stage = .idle
            } label: {
                Text("取消")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.bordered)
            .padding(.horizontal, 20)
            .padding(.bottom, 22)
        }
    }

    // 成功：上面显示「成功」，下面「完成」按钮
    private func successView(_ rec: CardRecord) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 54))
                .foregroundStyle(.green)
                .padding(.top, 30)
            Text("成功")
                .font(.title.weight(.bold))

            VStack(spacing: 6) {
                Text(rec.uid.isEmpty ? "（无 UID）" : rec.uid)
                    .font(.system(size: 20, weight: .semibold, design: .monospaced))
                Text(rec.tech)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(rec.cloneable ? "结论：可克隆到贴纸，实现一碰开" : "结论：加密/高安全卡，克隆难度大")
                    .font(.footnote)
                    .foregroundStyle(rec.cloneable ? .green : .orange)
            }
            .padding(.horizontal, 20)

            Spacer()

            Button {
                dismiss()
            } label: {
                Text("完成")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 14))
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 22)
        }
    }

    private func failedView(_ msg: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "xmark.octagon.fill")
                .font(.system(size: 46))
                .foregroundStyle(.red)
                .padding(.top, 34)
            Text("失败")
                .font(.title2.weight(.bold))
            Text(msg)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            Spacer()

            Button {
                stage = .scanning
                reader.errorText = nil
                reader.begin()
            } label: {
                Text("重试")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 15)
                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 14))
            }
            .padding(.horizontal, 20)

            Button {
                dismiss()
            } label: {
                Text("完成")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
            }
            .buttonStyle(.bordered)
            .padding(.horizontal, 20)
            .padding(.bottom, 22)
        }
    }
}