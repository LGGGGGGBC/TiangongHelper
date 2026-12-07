# 天工助手 · TiangongHelper

只服务天津工业大学的 iOS 校园小工具：**课表 + 校园入口 + 一卡通余额/消费流水**。本地存储、无后端、无账号、可自签。

架构参考 `aNother1332/sustech-mobile-ios`（单校聚合客户端：协议层与界面分离），代码为本项目重写，MIT。

## 功能

- 课表：周网格、今日、左右切周、当前周次自动计算、单双周过滤、点击编辑
- 导入导出：ICS 解析（含 RRULE）、CSV 导入、CSV/ICS 导出
- 余额：一卡通余额、宿舍电费，接口地址/请求头/字段路径自己填，带测试按钮
- 消费流水：填列表路径与三个字段名，直接刷最近记录，带合计、下拉刷新、前 3 笔预览
- 校园入口：教务、信息门户、学生服务网、网络自助服务；微信扫一扫、支付宝、企业微信、完美校园直达

## 为什么喝水洗澡整合不了

宿舍浴室、直饮水机的水控机属后勤外包设备，靠机身二维码跳厂商小程序计费，无公开接口。App 里只做“微信扫一扫”入口。

## 余额与流水为何是“可配置”

完美校园（新开普）接口无公开文档，登录需微信 openid + 签名。写死地址只会做出一个很快失效的 App，所以做成通用查询器：把你抓到的请求填进来，按 JSON 路径取值。

## 构建（无 Mac 也行）

1. Actions → `Build unsigned IPA` → Run workflow
2. 下载 artifact `TiangongHelper-unsigned-ipa`
3. 用 AltStore / SideStore / Sideloadly 签名安装

本地有 Mac：

```bash
brew install xcodegen
xcodegen generate
open TiangongHelper.xcodeproj
```

## 自签限制

免费 Apple ID：7 天过期、最多 3 个 App、iOS 16+ 需开开发者模式、无推送/无 App Group（所以没做小组件）。

## 已知边界

- URP 教务未做自动登录抓取（登录页有图形验证码，接口无公开文档），当前走课表导入
- 余额查询为“重放你的请求”，不代管账号，数据仅存本机
- ICS 时间按“最近节次”换算，导入后请核对作息
