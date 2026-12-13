import CoreImage.CIFilterBuiltins
import SwiftUI
import UIKit

/// Native login (QR / password / SMS) driving the extracted NativeLoginFlow.
struct LoginView: View {
  @EnvironmentObject private var accounts: AccountContext
  @Environment(\.dismiss) private var dismiss
  @StateObject private var flow = NativeLoginFlow(expectedUID: nil)
  @State private var method: NativeLoginMethod = .qr
  @State private var username = ""
  @State private var password = ""
  @State private var phone = ""
  @State private var country = 86
  @State private var smsCode = ""
  @State private var riskCode = ""

  var body: some View {
    NavigationStack {
      Form {
        Picker("登录方式", selection: $method) {
          ForEach(NativeLoginMethod.allCases) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented)
        .listRowBackground(Color.clear)

        switch method {
        case .qr: qrSection
        case .password: passwordSection
        case .sms: smsSection
        }

        if let issue = flow.issue {
          Section {
            Label(issue, systemImage: "exclamationmark.triangle")
              .foregroundStyle(.red)
          }
        }
      }
      .navigationTitle("登录")
      .navigationBarTitleDisplayMode(.inline)
      .toolbar {
        ToolbarItem(placement: .cancellationAction) {
          Button("取消") { flow.cancel(); dismiss() }
        }
      }
      .onAppear { flow.activate() }
      .onDisappear { flow.cancel() }
      .onChange(of: flow.completedUID) { _, uid in
        if uid != nil {
          Task {
            await accounts.refresh()
            dismiss()
          }
        }
      }
      .sheet(item: $flow.captcha) { captcha in
        GeetestView(challenge: captcha) { solution in
          flow.solved(solution, challengeID: captcha.id)
        }
      }
    }
  }

  @ViewBuilder
  private var qrSection: some View {
    Section {
      VStack(spacing: 14) {
        if let ticket = flow.ticket, let image = qrImage(ticket.url.absoluteString) {
          Image(uiImage: image)
            .interpolation(.none)
            .resizable()
            .scaledToFit()
            .frame(width: 210, height: 210)
            .padding(14)
            .glassEffect(.regular, in: .rect(cornerRadius: 18))
        } else {
          ProgressView().frame(height: 238)
        }
        Text(flow.status).foregroundStyle(.secondary)
        if flow.expiry.map({ $0 < Date() }) ?? false {
          Button("重新获取", systemImage: "arrow.clockwise") { flow.startQR() }
            .buttonStyle(.glassProminent)
        }
      }
      .frame(maxWidth: .infinity)
      .listRowBackground(Color.clear)
    }
    .onAppear { if method == .qr { flow.startQR() } }
  }

  @ViewBuilder
  private var passwordSection: some View {
    Section("账号密码登录") {
      TextField("用户名 / 手机号 / 邮箱", text: $username)
        .textContentType(.username)
      SecureField("密码", text: $password)
        .textContentType(.password)
      Button("登录") {
        flow.password(username, password)
      }
      .disabled(flow.busy || username.isEmpty || password.isEmpty)
    }
    if let risk = flow.risk {
      riskSection(risk)
    }
  }

  @ViewBuilder
  private var smsSection: some View {
    Section("短信登录") {
      HStack {
        TextField("区号", value: $country, format: .number)
          .frame(width: 64)
          .keyboardType(.numberPad)
        TextField("手机号", text: $phone)
          .keyboardType(.phonePad)
          .textContentType(.telephoneNumber)
      }
      HStack {
        TextField("短信验证码", text: $smsCode)
          .keyboardType(.numberPad)
        Button("发送") { flow.sendSMS(phone, country) }
          .disabled(flow.busy || phone.isEmpty)
      }
      if !flow.maskedPhone.isEmpty {
        Text("验证码已发送至 \(flow.maskedPhone)")
          .font(.footnote).foregroundStyle(.secondary)
      }
      Button("登录") {
        flow.sms(phone, country, smsCode)
      }
      .disabled(flow.busy || smsCode.isEmpty)
    }
    if flow.risk != nil {
      riskSection(flow.risk!)
    }
  }

  @ViewBuilder
  private func riskSection(_ risk: MobileRiskContext) -> some View {
    Section("安全验证") {
      Text("账号存在风险，需要短信验证").font(.footnote).foregroundStyle(.secondary)
      HStack {
        TextField("短信验证码", text: $riskCode)
          .keyboardType(.numberPad)
        Button("发送") { flow.sendRiskSMS() }
          .disabled(flow.busy)
      }
      Button("验证并继续") { flow.verifyRisk(riskCode) }
        .disabled(flow.busy || riskCode.isEmpty)
      Link("打开验证页面", destination: risk.url)
    }
  }

  private func qrImage(_ string: String) -> UIImage? {
    let filter = CIFilter.qrCodeGenerator()
    filter.message = Data(string.utf8)
    filter.correctionLevel = "M"
    guard let output = filter.outputImage else { return nil }
    let scaled = output.transformed(by: CGAffineTransform(scaleX: 10, y: 10))
    guard let cg = CIContext().createCGImage(scaled, from: scaled.extent) else { return nil }
    return UIImage(cgImage: cg)
  }
}

