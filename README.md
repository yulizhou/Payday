<p align="center">
  <img src="Resources/Payday.png" width="96" alt="叼着金币的柯基">
</p>
<h1 align="center">Payday</h1>
<p align="center">在 Mac 菜单栏看工资一秒一秒涨，下班和喜欢的角色一起放烟花。</p>
<p align="center">
  <a href="https://github.com/yulizhou/Payday/releases/latest/download/Payday-macOS-arm64.zip"><strong>下载最新版</strong></a> ·
  <a href="https://github.com/yulizhou/Payday/releases/latest">版本说明</a> ·
  <a href="https://github.com/yulizhou/Payday/releases/latest/download/Payday-macOS-arm64.zip.sha256">SHA-256</a>
  <br>
  <sub>Apple 芯片 · macOS 14 及以上</sub>
</p>

<p align="center">
  <img src="docs/menu-bar.png" width="252" alt="工作时显示今日收入，休息时只显示时钟">
</p>
<p align="center">
  <img src="docs/working.png" width="300" alt="上班时的实时收入和下班倒计时">
  <img src="docs/finished.png" width="300" alt="下班时的夕阳和今日收入汇总">
</p>

- 点开时钟查看本月计薪日、日薪、时薪、秒薪和下班倒计时。午休和非工作时间，菜单栏只显示时钟。
- 默认按当月排班折算日薪，支持单休、双休和自定义排班。自动同步中国大陆节假日和调休，假期与休息日重叠时只扣一次，补班计入工作日。
- 在「工资与作息 → 休假与补班」里可以逐月核对计薪日，手动调整的日期优先。需要按固定天数折算时，可在「日薪折算」里切换。
- 支持切换 9 位像素陪伴角色（柯基与 8 位 AI 娘），联动进度条配色、鼓励语与下班烟花。
- 支持在应用内检查更新，点击「更新并重启」即可下载、校验并安装新版。
- 工资和作息只保存在本机。共享屏幕前，点一下眼睛就能隐藏金额。

## 陪伴角色

内置默认的**柯基**与 **8 位像素 AI 娘**，在详情页右上角「…」或菜单栏右键的「切换角色」子菜单里即选即切，也可以在「工资与作息」的 3×3 像素面板中挑选，并直接预览下班动画。切换后**四季与时段背景保持不变**，工作进度条配色（适配浅色与深色）、摸头鼓励语和下班烟花会随角色同步变化。

<p align="center">
  <img src="docs/buddies.png" width="760" alt="9 位像素陪伴角色：日间工作态、夜间睡觉彩蛋与专属进度条配色">
</p>

| 角色 | 昵称 | 睡觉彩蛋 | 进度条、专属烟花与下班庆祝 |
| --- | --- | --- | --- |
| **柯基**（默认） | 小狗 | 趴着打盹 | 随四季渐变 · 爪印烟花 · 跃过终点线叼住金币 |
| **DeepSeek 娘** | 大肥鱼 | 扣铁盆，捧白米饭碗 | 钴蓝天蓝渐变 · 喷水鲸鱼烟花 · 铁盆落地，米饭和金币弹起 |
| **Claude 娘** | 克劳迪娅 | 抱星芒皮书 | 暖橙琥珀渐变 · 八向星芒烟花 · 翻开皮书，金币从书脊升起 |
| **ChatGPT 娘** | 小白龙 | 抱小云朵流口水 | 紫罗兰薰衣草渐变 · 星光云朵烟花 · 乘云追逐金币龙珠 |
| **Gemini 娘** | 哈基米 | 抱大香蕉 | 蓝紫樱粉渐变 · 四角星烟花 · 踩香蕉皮漂移，头顶金币 |
| **MiniMax 娘** | 小大 | 怀抱帽顶小章鱼 | 珊瑚玫粉渐变 · 小章鱼烟花 · 追光灯下打板谢幕 |
| **Kimi 娘** | 月月 | 趴在电钢琴上 | 午夜蓝青 / 月光金 · 弯月抱星烟花 · 连跳五步踏响琴键 |
| **Grok 娘** | 格罗克 | 额头架红蓝墨镜，横抱巨斧 | 酒红香槟金渐变 · 双刃战斧烟花 · 劈石取金，戴上红蓝墨镜 |
| **GLM 娘** | 狐狐 | 拉下睡眼罩，抱赛博鸡蛋 | 黑银电光蓝渐变 · 狐狸头烟花 · 三段闪现，打开赛博鸡蛋 |

<details>
<summary>展开看看 9 位角色的下班庆祝</summary>

<p align="center">
  <img src="docs/buddies-celebration.png" width="760" alt="9 位角色各自的下班庆祝动作与专属烟花">
</p>

</details>

## 开始使用

解压后将 `Payday.app` 拖进「应用程序」并打开。填好月薪和作息，点击「开始计薪」。

> 打不开的话，在「系统设置 → 隐私与安全性」中选择「仍要打开」即可。没办法，暂时没买开发者账号

[角色图鉴](docs/buddies.png) · [四季风景](docs/all-scenes.png) · [下班动画](docs/clock-out.mp4) · [隐私说明](PRIVACY.md) · [源码构建](docs/development.md) · [MIT 许可](LICENSE)
