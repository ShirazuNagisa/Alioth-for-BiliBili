import AliothDesignSystem
import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI

/// 扫码登录页：居中图标、简短说明、一个主按钮。
///
/// 二维码用 CoreImage 原生生成；生成后每 2 秒轮询一次，
/// 离开页面时 `.task` 自动取消轮询。
struct LoginView: View {
  @Environment(\.accountModel) private var account
  @Environment(\.dismiss) private var dismiss

  @State private var ticket: QRLoginTicket?
  @State private var phase: Phase = .idle
  @State private var isStarting = false
  @ScaledMetric(relativeTo: .body) private var qrSize: CGFloat = 200

  private enum Phase: Equatable {
    case idle
    case waiting
    case scanned
    case expired
    case failed(String)
  }

  var body: some View {
    ScrollView {
      VStack(spacing: Spacing.xl) {
        header
        if ticket != nil || phase != .idle {
          content
        }
      }
      .padding(Spacing.xl)
      .frame(maxWidth: .infinity)
    }
    // 主按钮固定在安全区，任何 Dynamic Type 档位都不会被内容挤出屏幕。
    .safeAreaInset(edge: .bottom) {
      primaryButton
        .padding(.horizontal, Spacing.xl)
        .padding(.vertical, Spacing.m)
        .background(.bar)
    }
    .navigationTitle("登录")
    .navigationBarTitleDisplayMode(.inline)
    .toolbar {
      ToolbarItem(placement: .cancellationAction) {
        Button("取消") { dismiss() }
      }
    }
    .task(id: ticket?.key) { await poll() }
  }

  private var header: some View {
    VStack(spacing: Spacing.m) {
      Image(systemName: "qrcode.viewfinder")
        .font(.largeTitle)
        .foregroundStyle(Color.accentColor)
      Text("扫码登录")
        .font(.title2.weight(.semibold))
      Text("使用哔哩哔哩手机客户端扫描二维码。")
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
    }
  }

  @ViewBuilder private var content: some View {
    switch phase {
    case .idle:
      EmptyView()
    case .waiting, .scanned:
      qrCode
      Text(phase == .scanned ? "已扫码，请在手机上确认" : "等待扫码")
        .font(.footnote)
        .foregroundStyle(.secondary)
    case .expired:
      Text("二维码已过期")
        .font(.footnote)
        .foregroundStyle(.secondary)
    case .failed(let message):
      Text(message)
        .font(.footnote)
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
    }
  }

  @ViewBuilder private var qrCode: some View {
    if let ticket, let image = Self.qrCode(for: ticket.url.absoluteString) {
      Image(image, scale: 1, orientation: .up, label: Text("登录二维码"))
        .interpolation(.none)
        .resizable()
        .scaledToFit()
        .frame(width: min(qrSize, 260), height: min(qrSize, 260))
        .padding(Spacing.l)
        .background(
          .quaternary,
          in: ConcentricRectangle(corners: .concentric(minimum: .fixed(CornerRadius.card)))
        )
    } else {
      ProgressView()
        .frame(width: min(qrSize, 260), height: min(qrSize, 260))
    }
  }

  @ViewBuilder private var primaryButton: some View {
    switch phase {
    case .idle:
      Button {
        Task { await start() }
      } label: {
        if isStarting {
          ProgressView()
        } else {
          Text("扫码登录")
        }
      }
      .buttonStyle(.borderedProminent)
      .controlSize(.large)
      .disabled(account == nil || isStarting)
    case .waiting, .scanned:
      EmptyView()
    case .expired, .failed:
      Button("重新获取") {
        Task { await start() }
      }
      .buttonStyle(.borderedProminent)
      .controlSize(.large)
      .disabled(account == nil || isStarting)
    }
  }

  // MARK: - 登录

  private func start() async {
    guard let login = account?.login else { return }
    isStarting = true
    defer { isStarting = false }
    do {
      ticket = try await login.startQR()
      phase = .waiting
    } catch {
      ticket = nil
      phase = .failed(error.localizedDescription)
    }
  }

  /// 每 2 秒轮询一次；任务随视图消失自动取消。
  private func poll() async {
    guard let ticket, let login = account?.login else { return }
    while !Task.isCancelled {
      if let expiresAt = ticket.expiresAt, Date() >= expiresAt {
        phase = .expired
        return
      }
      do {
        switch try await login.pollQR(ticket) {
        case .waiting:
          phase = .waiting
        case .scanned:
          phase = .scanned
        case .confirmed:
          // 适配层已经写好钥匙串并刷新账号状态，这里只需收起登录页。
          dismiss()
          return
        case .expired:
          phase = .expired
          return
        case .failed(let message):
          phase = .failed(message)
          return
        }
      } catch {
        guard !Task.isCancelled else { return }
        phase = .failed(error.localizedDescription)
        return
      }
      do {
        try await Task.sleep(for: .seconds(2))
      } catch {
        return
      }
    }
  }

  /// CoreImage 原生二维码，不引第三方。
  private static func qrCode(for string: String) -> CGImage? {
    let filter = CIFilter.qrCodeGenerator()
    filter.message = Data(string.utf8)
    filter.correctionLevel = "M"
    guard let output = filter.outputImage else { return nil }
    return CIContext().createCGImage(output, from: output.extent)
  }
}

#Preview("登录页") {
  NavigationStack {
    LoginView()
  }
  .environment(\.accountModel, AccountModel.preview(.guest))
}
