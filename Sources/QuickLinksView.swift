import SwiftUI
import UIKit

struct QuickLink: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let systemImage: String
    let url: String
}

struct QuickLinksView: View {
    @State private var failedTitle: String?

    private let campusLinks: [QuickLink] = [
        QuickLink(title: "教务系统", subtitle: "jwxs.tiangong.edu.cn · URP 选课/课表/成绩",
                  systemImage: "graduationcap", url: "https://jwxs.tiangong.edu.cn"),
        QuickLink(title: "信息门户", subtitle: "统一身份认证 pt.tiangong.edu.cn",
                  systemImage: "person.badge.key", url: "https://pt.tiangong.edu.cn/cas/login"),
        QuickLink(title: "学生服务网", subtitle: "ssfw.tjut.edu.cn",
                  systemImage: "doc.text", url: "http://ssfw.tjut.edu.cn/ssfw/index.do"),
        QuickLink(title: "网络与自助服务", subtitle: "网费缴纳、宿舍网自助 · nic.tiangong.edu.cn",
                  systemImage: "wifi.router", url: "https://nic.tiangong.edu.cn")
    ]

    var body: some View {
        NavigationStack {
            List {
                CampusCardSection()

                Section {
                    Button {
                        open("weixin://scanqrcode", title: "微信扫一扫")
                    } label: {
                        linkRow(title: "微信扫一扫", subtitle: "喝水、洗澡、洗衣机的码都在这里扫",
                                systemImage: "qrcode.viewfinder")
                    }
                    Button {
                        open("alipays://", title: "支付宝")
                    } label: {
                        linkRow(title: "支付宝", subtitle: "校园派 / 一卡通充值、食堂付款码",
                                systemImage: "yensign.circle")
                    }
                } header: {
                    Text("扫码与付款")
                } footer: {
                    Text("宿舍浴室、直饮水机的水控机是后勤外包设备，只能现场扫码计费，没有可对接的接口，所以这里做的是把扫码入口收到一个 App 里。")
                }

                Section("第三方 App") {
                    Button {
                        open("wxwork://", title: "企业微信")
                    } label: {
                        linkRow(title: "企业微信", subtitle: "校园卡、门禁、缴电费都在天工企业号里",
                                systemImage: "building.2.crop.circle")
                    }
                    Button {
                        open("https://www.17wanxiao.com/down", title: "完美校园")
                    } label: {
                        linkRow(title: "完美校园", subtitle: "新开普官方客户端 · 充值、账单、电费",
                                systemImage: "c.circle")
                    }
                }

                Section("学校系统") {
                    ForEach(campusLinks) { link in
                        Button {
                            open(link.url, title: link.title)
                        } label: {
                            linkRow(title: link.title, subtitle: link.subtitle, systemImage: link.systemImage)
                        }
                    }
                }

                Section {
                    Text("这些页面都在内嵌浏览器里打开，登录状态可以和 Safari 分开，密码不会经过本 App。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("校园")
            .alert("没有找到这个 App", isPresented: Binding(
                get: { failedTitle != nil },
                set: { if !$0 { failedTitle = nil } }
            )) {
                Button("好", role: .cancel) { failedTitle = nil }
            } message: {
                Text("请先安装对应的 App 后再试。")
            }
        }
    }

    private func linkRow(title: String, subtitle: String, systemImage: String) -> some View {
        HStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.title3)
                .frame(width: 32)
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.headline)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "arrow.up.right")
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 2)
    }

    private func open(_ string: String, title: String) {
        guard let url = URL(string: string) else { return }
        UIApplication.shared.open(url) { success in
            if !success { failedTitle = title }
        }
    }
}
