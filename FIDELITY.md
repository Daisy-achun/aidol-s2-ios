# 画面还原（FIDELITY）

对照对象是网页手机壳**里面**的那一块屏幕，不是外面的金属边框、侧键和桌面说明文字。网页源码在 `reference/web`（本地参考，不进 git），分支 `feat/app-bluetooth-integration`，提交 `30f08f9`。

## 画布和 CSS → SwiftUI

手机壳写着 iPhone 17 Pro Max，但量到的内屏不是 440×956。

| 项目 | 网页实测 | iOS |
| --- | --- | --- |
| 内屏 | `--phone-width: 430px`，`--phone-height: 932px` | 设计画布 **430×932 pt** |
| 圆角 / 边框 | 半径 55、边框 11 | 不画。这是外壳，不是页面 |
| 灵动岛 | 距顶 12，126×37，圆角 20 | 不画。用系统岛 |
| Home 条 | 距底 8，134×5 | 不画。用系统横条 |
| 安全区 | 桌面壳 `--safe-top: 56px`，`--safe-bottom: 34px` | 用这台手机自己的安全区。17 Pro Max 顶部大约 59–62 pt，比网页的 56 略高，避免内容钻进真岛 |
| 标签栏 | 高 64 + 底部安全区 | 系统 `TabView`，高度由系统决定 |
| 假状态栏 | 时间、5G、电量画在页面里 | 不画。系统状态栏代替 |

**1 CSS px = 1 pt。** 字号、间距、圆角按这个数字搬。例如问候语 `1.55rem` = 24.8 pt，大数字 `2.1rem` = 33.6 pt，卡片圆角 28。

截图是 `[data-phone-screen]` 元素、`deviceScaleFactor: 3`。元素框是 **430×932 CSS px**，PNG 是 **1290×2796**。17 Pro Max 模拟器是 440×956 pt、1320×2868 px，所以这两张图不能像素级叠在一起。不要把网页壳拉成 440。在 17 Pro Max 上保持 1:1 点尺寸，多出来的 10 pt 宽、约 24 pt 高交给弹性布局和系统安全区。比 430 窄的手机把整页按 `min(1, 屏宽/430)` 缩小，布局不重排。

网页 `color-scheme: light`，没有暗色主题。App 用 `UIUserInterfaceStyle = Light`，并强制浅色。

## 每屏对照

状态：matched 是结构和文案已按网页对齐；fixed 是这次从旧的意译改回来的；different 是有意留下的差别。

| 屏幕 | 状态 | 说明 |
| --- | --- | --- |
| 首页 `/home1` | fixed | 问候、今日在窝 7.0 小时、与昨天持平、和我聊聊、猫猫数据、四宫格、五条记录。文案与网页一致。猫图用抠图或 `companion-cat-layer.png`。 |
| 陪伴 `/` | fixed | 全屏循环视频、名字胶囊、语音按钮、气泡「刚才」、输入框「和我聊聊...」。秋秋使用打包的 `scene-loop.mp4`。 |
| 健康 `/trends` | fixed | 标题、分数 96 / 优秀、洞察「咪酱整体状态平稳，当前 4.45 kg。」、日/月/年、点进看板、日常节奏、近期变化。分数和洞察用模拟表，不随猫名改成秋秋，和网页一样。 |
| 发现 `/discover` | fixed | 推荐信息流、猫猫知识（精选、分类、小贴士、文章）、关注空状态。文案与封面路径与网页相同。 |
| 我的 `/settings` | fixed | 横幅、亲密度 86 / 和你很亲、连续陪伴 12、等级 4、形象卡、秤卡、偏好、账号行、关于。关于里的账号是「用户33801」。 |
| 通知 | fixed | 全部 / 未读，五条通知原文。 |
| 发布 | fixed | 话题、500 字、配图、位置。 |
| 搜索 | fixed | 最近搜索、热门词、无结果提示。 |
| 账号 | fixed | 账号详情、切换、退出、删除。固定账号不能删。 |
| 称重 | fixed | 空秤「请让小猫上秤」、读数中、测量完成、保存记录、演示标签。未连接时按钮是「连接小咪」「没有硬件？用演示模式」。 |
| 登录欢迎 | fixed | 「窝里的健康知己」「窝知」和原来的两句按钮。 |
| 登录表单 | fixed | 进入窝知、新建账号 / 登录已有、演示账号速登。 |
| 问卷 | fixed | 「认识你的猫猫」五题。 |
| 传照片 | fixed | 「为 {名字} 制作专属形象」「稍后再说，先进入窝知」。 |
| 启动 | matched | 「正在唤醒窝知…」。 |

## 仍不一样的地方

这些是平台或系统栏的选择，不是漏改。

| 位置 | 网页 | iOS | 原因 |
| --- | --- | --- | --- |
| 状态栏、灵动岛、Home 条 | 画在壳里 | 系统绘制 | 原生系统栏。页面里不再做一套假的 |
| 底部五个标签 | 自定义栏，选中有浅棕底 | 系统 `TabView`，棕色图标和「首页 / 陪伴 / 健康 / 发现 / 我的」 | 跟手势和系统标签栏行为。选中图标底下的浅色圆角块系统栏做不到 |
| 返回 | 页面里的 ‹，无边缘滑动 | `NavigationStack` 系统返回，全屏都可以边缘滑回 | 系统返回更稳 |
| 称重 / 通知 / 发布 / 搜索 / 账号的顶栏 | 页面自己画标题和返回 | 系统导航栏，标题沿用网页，按钮用系统字体 | 系统栏。正文仍是网页的字号和 Outfit |
| 称重未连接提示 | 「请先点「连接小咪」，在弹窗里选择 cu.JDY-31-SPP」 | 「请先点「连接小咪」，在系统列表里选择猫窝体重秤」 | iPhone 没有 Chrome 串口选择器。实物模块若仍是经典蓝牙 JDY-31，系统蓝牙列表也连不上，设置里写明了，并保留演示模式 |
| 设置里的配对说明 | 「先在 Mac 系统蓝牙里配对 JDY-31-SPP」和 Chrome 的 `cu.JDY-31-SPP` | 「在系统蓝牙里靠近并连接猫窝体重秤」 | 同上，只改这句做不到的说明，模式名称仍是「实物蓝牙 / 演示模式」 |
| 首页开销、疫苗、生日 | 刷新页面会丢 | 记在本机 | 同一套文案，数据留下来 |
| 编辑生日 / 开销 / 疫苗 / 绑秤 | 底部浮层 | 系统 sheet，可下拉关闭 | 编辑用系统表单 |
| 退出、删除账号 | `window.confirm` | 系统警告框，原文保留 | 系统对话框 |
| 体重看板 | 盖住手机壳的浮层 | 系统大 sheet，左右滑 | 系统表单 |
| 字体 | Outfit + 苹方 | 页面正文同样是 Outfit（400/500/600/700，`AIdolS2/Fonts`，许可在 `Fonts/OFL.txt`），中文落到苹方。导航栏、标签、警告、键盘用系统字体 | 按约定，系统栏不换字体 |
| 标签栏高度、安全区 | 壳里写死 56 / 34 / 64 | 跟着这台手机 | 17 Pro Max 上点尺寸不放大 |

## 系统体验（Native UX improvements）

页面看起来仍是网页那一套颜色和文案。下面这些用 iOS 自己的手感，因为这样更好用。

- **触感**：体重锁定成功、按钮按下、切换标签、登录或保存成功、失败或离线，分别有轻点、选择和通知触感。
- **动画**：按钮按下缩到 0.96，用弹簧；标签、图表分段、气泡滚到底也用弹簧，而不是网页的定时过渡。
- **返回**：称重、通知、发布、搜索、账号、文章都在导航栈里，从屏幕左缘滑回去。称重会藏起底部标签。
- **下拉刷新**：首页、健康、发现、我的、通知可以下拉刷新。离线时提示「现在离线，先给你看窝里存好的内容」，不把列表清空。
- **加载和失败**：启动是「正在唤醒窝知…」加一条骨架。生成形象时预览上盖骨架。对话等待是「呼噜……在想…」。聊天、形象、搜索、通知在离线时有一句人话，不甩错误码。
- **键盘**：陪伴、发布、搜索、登录可以点空白或键盘上的「完成」收起；列表跟着键盘让开，滑动也能收起。
- **图片和视频**：静图走资源目录和内存缓存，远程形象另存到缓存目录，避免来回闪。mp4 用 `AVQueuePlayer` 静音循环自动播放，底下垫海报帧。GIF / WebP 用 ImageIO 逐帧，不冻成一张静图。
- **启动**：不在启动时等网络。小猫体重模拟数据打在包里，打开就能看到 4.45 kg。
- **旁白**：图标按钮有标签（搜索、通知、添加、去称重、点赞、发送、语音陪伴等）。装饰图不进旁白。
- **动态字体**：只放开到超大（xSmall…xLarge）。再大也停在这一档，并按最多约 1.08 倍缩放网页字号，避免 1:1 布局被撑破。
- **颜色**：强制浅色，跟网页 `color-scheme: light` 一致。没有暗色主题就不做暗色。

## 素材

`app/public` 和 `app/src/assets` 里的 **97** 个文件都打进了包，文件名不变。另外两张从 git 历史收回的 `cat-idle.jpg`、`cat-wave.jpg`（提交 `5c73f2b` 从 `app/public/images` 删掉，`CatMascot.tsx` 仍在引用）也按原文件名放进来，一共 99 个。画布仍是实测的 **430×932**。

- 静图（jpg / png / svg）在 `Assets.xcassets`，imageset 名字由路径改成双下划线，避免 `knowledge-food.jpg` 这种重名。imageset 里面的文件仍是原来的文件名。
- mp4 在 `AIdolS2/WebMedia/...`，按网页路径播放。
- GIF / WebP 也在 `WebMedia`。资源目录里的 `UIImage` 不会动，所以它们不进 imageset，用 ImageIO 播放。
- 同一份文件还留在 `WebMedia`，方便按网页路径查找。


| Web 路径 | iOS 资源 | 出现的界面 | 状态 |
| --- | --- | --- | --- |
| `/icons.svg` | Assets.xcassets/icons.imageset（文件名 icons.svg） | 工程资源，界面未引用 | 已收录，路由界面未直接使用 |
| `/favicon.svg` | Assets.xcassets/favicon.imageset（文件名 favicon.svg） | 工程资源，界面未引用 | 已收录，路由界面未直接使用 |
| `/data/kitten-weight-sim.xlsx` | WebMedia/data/kitten-weight-sim.xlsx | 未引用 | 已收录，路由界面未直接使用 |
| `/images/companion-kitten.jpg` | Assets.xcassets/images__companion-kitten.imageset（文件名 companion-kitten.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/health-metric-icons.jpg` | Assets.xcassets/images__health-metric-icons.imageset（文件名 health-metric-icons.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/xiaomi-product.jpg` | Assets.xcassets/images__xiaomi-product.imageset（文件名 xiaomi-product.jpg） | 我的 | 已收录，当前路由有引用 |
| `/images/weigh-kitten-celebrate.jpg` | Assets.xcassets/images__weigh-kitten-celebrate.imageset（文件名 weigh-kitten-celebrate.jpg） | 称重 | 已收录，当前路由有引用 |
| `/images/xiaomi-exploded.jpg` | Assets.xcassets/images__xiaomi-exploded.imageset（文件名 xiaomi-exploded.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/cat-idle.jpg` | Assets.xcassets/images__cat-idle.imageset（文件名 cat-idle.jpg） | CatMascot 站立（组件未挂到路由） | 已收录，CatMascot 使用 |
| `/images/cat-wave.jpg` | Assets.xcassets/images__cat-wave.imageset（文件名 cat-wave.jpg） | CatMascot 招手（组件未挂到路由） | 已收录，CatMascot 使用 |
| `/images/cat-heart.jpg` | Assets.xcassets/images__cat-heart.imageset（文件名 cat-heart.jpg） | CatMascot 比心（组件未挂到路由） | 已收录，CatMascot 使用 |
| `/images/home-room-cushion.jpg` | Assets.xcassets/images__home-room-cushion.imageset（文件名 home-room-cushion.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/home-room.prev.jpg` | Assets.xcassets/images__home-room.prev.imageset（文件名 home-room.prev.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/home-room-v2-src.jpg` | Assets.xcassets/images__home-room-v2-src.imageset（文件名 home-room-v2-src.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/home-kitten.jpg` | Assets.xcassets/images__home-kitten.imageset（文件名 home-kitten.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/companion-cat-layer.jpg` | Assets.xcassets/images__companion-cat-layer.imageset（文件名 companion-cat-layer.jpg） | 首页 | 已收录，路由界面未直接使用 |
| `/images/home-room.jpg` | Assets.xcassets/images__home-room.imageset（文件名 home-room.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/cat-pet.jpg` | Assets.xcassets/images__cat-pet.imageset（文件名 cat-pet.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/companion-bg-ref.png` | Assets.xcassets/images__companion-bg-ref.imageset（文件名 companion-bg-ref.png） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/companion-cat-layer.png` | Assets.xcassets/images__companion-cat-layer.imageset（文件名 companion-cat-layer.png） | 首页 | 已收录，当前路由有引用 |
| `/images/home-scene.jpg` | Assets.xcassets/images__home-scene.imageset（文件名 home-scene.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/companion-cat-layer.pre-clean.png` | Assets.xcassets/images__companion-cat-layer.pre-clean.imageset（文件名 companion-cat-layer.pre-clean.png） | 首页 | 已收录，路由界面未直接使用 |
| `/images/auth/login-hero.jpg` | Assets.xcassets/images__auth__login-hero.imageset（文件名 login-hero.jpg） | 登录 | 已收录，当前路由有引用 |
| `/images/auth/login-hero-wozhi.jpg` | Assets.xcassets/images__auth__login-hero-wozhi.imageset（文件名 login-hero-wozhi.jpg） | 登录 | 已收录，路由界面未直接使用 |
| `/images/companion/mijiang-lick-paw.gif` | Bundle WebMedia/images/companion/mijiang-lick-paw.gif · ImageIO 逐帧播放 | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/companion-scene.mp4` | Bundle WebMedia/images/companion/companion-scene.mp4 · AVPlayer 循环静音自动播放 | 陪伴 | 已收录，当前路由有引用 |
| `/images/companion/companion-scene-end.jpg` | Assets.xcassets/images__companion__companion-scene-end.imageset（文件名 companion-scene-end.jpg） | 陪伴 | 已收录，路由界面未直接使用 |
| `/images/companion/mijiang-lick-paw-poster.jpg` | Assets.xcassets/images__companion__mijiang-lick-paw-poster.imageset（文件名 mijiang-lick-paw-poster.jpg） | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/companion-scene-poster.jpg` | Assets.xcassets/images__companion__companion-scene-poster.imageset（文件名 companion-scene-poster.jpg） | 陪伴 | 已收录，当前路由有引用 |
| `/images/companion/mijiang-nest-greenscreen.mp4` | Bundle WebMedia/images/companion/mijiang-nest-greenscreen.mp4 · AVPlayer 循环静音自动播放 | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/mijiang-lick-paw.webm` | WebMedia/images/companion/mijiang-lick-paw.webm | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/mijiang-lick-paw.mp4` | Bundle WebMedia/images/companion/mijiang-lick-paw.mp4 · AVPlayer 循环静音自动播放 | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/mijiang-nest-greenscreen-poster.jpg` | Assets.xcassets/images__companion__mijiang-nest-greenscreen-poster.imageset（文件名 mijiang-nest-greenscreen-poster.jpg） | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/mijiang-nest-greenscreen.webp` | Bundle WebMedia/images/companion/mijiang-nest-greenscreen.webp · ImageIO 逐帧播放 | 未挂路由的陪伴素材 | 已收录，当前路由有引用 |
| `/images/companion/mijiang-nest-greenscreen-poster.png` | Assets.xcassets/images__companion__mijiang-nest-greenscreen-poster.imageset（文件名 mijiang-nest-greenscreen-poster.png） | 未挂路由的陪伴素材 | 已收录，当前路由有引用 |
| `/images/paimomo/walk-ref.jpg` | Assets.xcassets/images__paimomo__walk-ref.imageset（文件名 walk-ref.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/paimomo/cat-ragdoll.jpg` | Assets.xcassets/images__paimomo__cat-ragdoll.imageset（文件名 cat-ragdoll.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/paimomo/splash.jpg` | Assets.xcassets/images__paimomo__splash.imageset（文件名 splash.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/paimomo/cat-hero.png` | Assets.xcassets/images__paimomo__cat-hero.imageset（文件名 cat-hero.png） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/paimomo/profile-ref.jpg` | Assets.xcassets/images__paimomo__profile-ref.imageset（文件名 profile-ref.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/paimomo/profile-bg.jpg` | Assets.xcassets/images__paimomo__profile-bg.imageset（文件名 profile-bg.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/paimomo/profile-header.jpg` | Assets.xcassets/images__paimomo__profile-header.imageset（文件名 profile-header.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/paimomo/cat-hero.jpg` | Assets.xcassets/images__paimomo__cat-hero.imageset（文件名 cat-hero.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/paimomo/cat-hero-card.jpg` | Assets.xcassets/images__paimomo__cat-hero-card.imageset（文件名 cat-hero-card.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/paimomo/ai-doctor.jpg` | Assets.xcassets/images__paimomo__ai-doctor.imageset（文件名 ai-doctor.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/paimomo/ai-chat-hero.jpg` | Assets.xcassets/images__paimomo__ai-chat-hero.imageset（文件名 ai-chat-hero.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/paimomo/dog-avatar.jpg` | Assets.xcassets/images__paimomo__dog-avatar.imageset（文件名 dog-avatar.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/paimomo/_frame_hero.jpg` | Assets.xcassets/images__paimomo___frame_hero.imageset（文件名 _frame_hero.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/paimomo/cat-avatar.jpg` | Assets.xcassets/images__paimomo__cat-avatar.imageset（文件名 cat-avatar.jpg） | 登录上传 / 默认头像 | 已收录，当前路由有引用 |
| `/images/health/icon-sleep.jpg` | Assets.xcassets/images__health__icon-sleep.imageset（文件名 icon-sleep.jpg） | 健康 | 已收录，当前路由有引用 |
| `/images/health/icon-activity.jpg` | Assets.xcassets/images__health__icon-activity.imageset（文件名 icon-activity.jpg） | 健康 | 已收录，当前路由有引用 |
| `/images/health/hero-kitten.jpg` | Assets.xcassets/images__health__hero-kitten.imageset（文件名 hero-kitten.jpg） | 健康备用 | 已收录，路由界面未直接使用 |
| `/images/health/icon-appetite.jpg` | Assets.xcassets/images__health__icon-appetite.imageset（文件名 icon-appetite.jpg） | 健康 | 已收录，当前路由有引用 |
| `/images/settings/profile-banner.jpg` | Assets.xcassets/images__settings__profile-banner.imageset（文件名 profile-banner.jpg） | 我的 | 已收录，当前路由有引用 |
| `/images/discover/discover-user-4.jpg` | Assets.xcassets/images__discover__discover-user-4.imageset（文件名 discover-user-4.jpg） | 发现 | 已收录，当前路由有引用 |
| `/images/discover/knowledge-food.jpg` | Assets.xcassets/images__discover__knowledge-food.imageset（文件名 knowledge-food.jpg） | 发现 / 搜索 | 已收录，当前路由有引用 |
| `/images/discover/knowledge-sleep.jpg` | Assets.xcassets/images__discover__knowledge-sleep.imageset（文件名 knowledge-sleep.jpg） | 发现 / 搜索 | 已收录，当前路由有引用 |
| `/images/discover/discover-user-1.jpg` | Assets.xcassets/images__discover__discover-user-1.imageset（文件名 discover-user-1.jpg） | 发现 | 已收录，当前路由有引用 |
| `/images/discover/discover-post-2.jpg` | Assets.xcassets/images__discover__discover-post-2.imageset（文件名 discover-post-2.jpg） | 发现 | 已收录，当前路由有引用 |
| `/images/discover/knowledge-play.jpg` | Assets.xcassets/images__discover__knowledge-play.imageset（文件名 knowledge-play.jpg） | 发现 / 搜索 | 已收录，当前路由有引用 |
| `/images/discover/discover-post-1.jpg` | Assets.xcassets/images__discover__discover-post-1.imageset（文件名 discover-post-1.jpg） | 发现 | 已收录，当前路由有引用 |
| `/images/discover/discover-post-4.jpg` | Assets.xcassets/images__discover__discover-post-4.imageset（文件名 discover-post-4.jpg） | 发现 | 已收录，当前路由有引用 |
| `/images/discover/discover-user-2.jpg` | Assets.xcassets/images__discover__discover-user-2.imageset（文件名 discover-user-2.jpg） | 发现 | 已收录，当前路由有引用 |
| `/images/discover/knowledge-health.jpg` | Assets.xcassets/images__discover__knowledge-health.imageset（文件名 knowledge-health.jpg） | 发现 / 搜索 | 已收录，当前路由有引用 |
| `/images/discover/discover-user-3.jpg` | Assets.xcassets/images__discover__discover-user-3.imageset（文件名 discover-user-3.jpg） | 发现 | 已收录，当前路由有引用 |
| `/images/discover/discover-post-5.jpg` | Assets.xcassets/images__discover__discover-post-5.imageset（文件名 discover-post-5.jpg） | 发现 | 已收录，当前路由有引用 |
| `/images/discover/knowledge-water.jpg` | Assets.xcassets/images__discover__knowledge-water.imageset（文件名 knowledge-water.jpg） | 发现 / 搜索 | 已收录，当前路由有引用 |
| `/images/discover/knowledge-groom.jpg` | Assets.xcassets/images__discover__knowledge-groom.imageset（文件名 knowledge-groom.jpg） | 发现 / 搜索 | 已收录，当前路由有引用 |
| `/images/discover/discover-post-3.jpg` | Assets.xcassets/images__discover__discover-post-3.imageset（文件名 discover-post-3.jpg） | 发现 | 已收录，当前路由有引用 |
| `/images/companion/lick-frames/seq-02.jpg` | Assets.xcassets/images__companion__lick-frames__seq-02.imageset（文件名 seq-02.jpg） | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/lick-frames/seq-06.jpg` | Assets.xcassets/images__companion__lick-frames__seq-06.imageset（文件名 seq-06.jpg） | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/lick-frames/seq-01.jpg` | Assets.xcassets/images__companion__lick-frames__seq-01.imageset（文件名 seq-01.jpg） | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/lick-frames/seq-09.jpg` | Assets.xcassets/images__companion__lick-frames__seq-09.imageset（文件名 seq-09.jpg） | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/lick-frames/seq-07.jpg` | Assets.xcassets/images__companion__lick-frames__seq-07.imageset（文件名 seq-07.jpg） | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/lick-frames/frame-06.jpg` | Assets.xcassets/images__companion__lick-frames__frame-06.imageset（文件名 frame-06.jpg） | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/lick-frames/frame-03.jpg` | Assets.xcassets/images__companion__lick-frames__frame-03.imageset（文件名 frame-03.jpg） | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/lick-frames/seq-10.jpg` | Assets.xcassets/images__companion__lick-frames__seq-10.imageset（文件名 seq-10.jpg） | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/lick-frames/seq-05.jpg` | Assets.xcassets/images__companion__lick-frames__seq-05.imageset（文件名 seq-05.jpg） | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/lick-frames/frame-02.jpg` | Assets.xcassets/images__companion__lick-frames__frame-02.imageset（文件名 frame-02.jpg） | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/lick-frames/frame-04.jpg` | Assets.xcassets/images__companion__lick-frames__frame-04.imageset（文件名 frame-04.jpg） | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/lick-frames/seq-04.jpg` | Assets.xcassets/images__companion__lick-frames__seq-04.imageset（文件名 seq-04.jpg） | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/lick-frames/frame-05.jpg` | Assets.xcassets/images__companion__lick-frames__frame-05.imageset（文件名 frame-05.jpg） | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/lick-frames/list.txt` | WebMedia/images/companion/lick-frames/list.txt | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/lick-frames/seq-08.jpg` | Assets.xcassets/images__companion__lick-frames__seq-08.imageset（文件名 seq-08.jpg） | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/lick-frames/frame-01.jpg` | Assets.xcassets/images__companion__lick-frames__frame-01.imageset（文件名 frame-01.jpg） | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/companion/lick-frames/seq-03.jpg` | Assets.xcassets/images__companion__lick-frames__seq-03.imageset（文件名 seq-03.jpg） | 未挂路由的陪伴素材 | 已收录，路由界面未直接使用 |
| `/images/fixed/qiuqiu/scene-loop.mp4` | Bundle WebMedia/images/fixed/qiuqiu/scene-loop.mp4 · AVPlayer 循环静音自动播放 | 秋秋形象 / 陪伴 | 已收录，当前路由有引用 |
| `/images/fixed/qiuqiu/cutout.png` | Assets.xcassets/images__fixed__qiuqiu__cutout.imageset（文件名 cutout.png） | 首页 / 陪伴 / 我的 | 已收录，当前路由有引用 |
| `/images/fixed/qiuqiu/scene-still.jpg` | Assets.xcassets/images__fixed__qiuqiu__scene-still.imageset（文件名 scene-still.jpg） | 秋秋形象 | 已收录，当前路由有引用 |
| `/images/fixed/qiuqiu/source.jpg` | Assets.xcassets/images__fixed__qiuqiu__source.imageset（文件名 source.jpg） | 素材库（当前路由未直接引用） | 已收录，路由界面未直接使用 |
| `/images/discover/knowledge/knowledge-food.jpg` | Assets.xcassets/images__discover__knowledge__knowledge-food.imageset（文件名 knowledge-food.jpg） | 发现 / 搜索 | 已收录，路由界面未直接使用 |
| `/images/discover/knowledge/knowledge-sleep.jpg` | Assets.xcassets/images__discover__knowledge__knowledge-sleep.imageset（文件名 knowledge-sleep.jpg） | 发现 / 搜索 | 已收录，路由界面未直接使用 |
| `/images/discover/knowledge/knowledge-play.jpg` | Assets.xcassets/images__discover__knowledge__knowledge-play.imageset（文件名 knowledge-play.jpg） | 发现 / 搜索 | 已收录，路由界面未直接使用 |
| `/images/discover/knowledge/knowledge-health.jpg` | Assets.xcassets/images__discover__knowledge__knowledge-health.imageset（文件名 knowledge-health.jpg） | 发现 / 搜索 | 已收录，路由界面未直接使用 |
| `/images/discover/knowledge/knowledge-water.jpg` | Assets.xcassets/images__discover__knowledge__knowledge-water.imageset（文件名 knowledge-water.jpg） | 发现 / 搜索 | 已收录，路由界面未直接使用 |
| `/images/discover/knowledge/knowledge-groom.jpg` | Assets.xcassets/images__discover__knowledge__knowledge-groom.imageset（文件名 knowledge-groom.jpg） | 发现 / 搜索 | 已收录，路由界面未直接使用 |
| `src/assets/vite.svg` | Assets.xcassets/src-assets__vite.imageset（文件名 vite.svg） | 工程资源，界面未引用 | 已收录，路由界面未直接使用 |
| `src/assets/hero.png` | Assets.xcassets/src-assets__hero.imageset（文件名 hero.png） | 工程资源，界面未引用 | 已收录，路由界面未直接使用 |
| `src/assets/react.svg` | Assets.xcassets/src-assets__react.imageset（文件名 react.svg） | 工程资源，界面未引用 | 已收录，路由界面未直接使用 |

### 曾经缺失、现已补回

| Web 路径 | 状态 |
| --- | --- |
| `/images/cat-idle.jpg` | 已从 git 历史收回（`5c73f2b` 删过）。在 `images__cat-idle`，`CatMascotView` 的 idle 姿态使用。网页这个组件没有挂到路由，iOS 同样不放进五个标签页。 |
| `/images/cat-wave.jpg` | 同上，imageset `images__cat-wave`，点一下吉祥物时切到招手，约 1.4 秒后回到原姿态。 |
