#!/usr/bin/env python3
"""Build the local keyword lexicon used by Sift's on-device profiler.

The lexicon is deliberately curated: news vocabulary, company/product names,
technology terms and a small set of combinatorial phrases that really occur in
Chinese tech headlines. It is not a generic dictionary and it never leaves the
device.

Run: python tools/build_keywords.py
"""
import json
import os
import re

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "keywords", "tech_keywords.json")

GROUPS = {
    "ai": """
人工智能 生成式人工智能 通用人工智能 大模型 语言模型 基础模型 推理模型 多模态 多模态模型
开源模型 闭源模型 模型训练 模型推理 模型微调 微调 预训练 后训练 强化学习 监督学习 无监督学习
深度学习 机器学习 神经网络  Transformer 注意力机制 混合专家 MoE 蒸馏 量化 剪枝 对齐
RLHF 思维链 上下文窗口 长上下文 提示词 提示工程 RAG 检索增强 向量数据库  embedding 语义搜索
智能体 Agent 多智能体 自主智能体 具身智能 世界模型 空间智能 物理AI 端侧模型 端侧AI 边缘AI
AI编程 AI搜索 AI浏览器 AI助手 AI客服 AI营销 AI视频 AI音乐 AI绘画 AI写作 AI翻译 AI教育
AI医疗 AI制药 AI金融 AI法律 AI办公 AI玩具 AI眼镜 AI手机 AI PC AI服务器 AI芯片 AI算力
算力 智算中心 数据中心 超算 集群 推理成本 token 上下文 模型评测 基准测试 榜单 幻觉
对齐问题 模型安全 AI安全 数据标注 合成数据 训练数据 数据飞轮 缩放定律 Scaling Law
""",
    "chip": """
芯片 半导体 集成电路 晶圆 晶圆厂 先进制程 成熟制程 3nm 2nm 1.4nm 5nm 7nm 光刻 光刻机
EUV DUV 蚀刻 沉积 封装 先进封装  Chiplet 小芯片 良率 产能 代工 晶圆代工 IDM 设计公司
GPU CPU NPU TPU ASIC FPGA EDA IP核 指令集 ARM x86 RISC-V 存储芯片 内存 DRAM NAND Flash
HBM HBM3 HBM4 固态存储 闪存 主控 接口芯片 模拟芯片 电源芯片 射频芯片 基带芯片 光芯片
硅光 光模块 光通信 交换机 路由器 服务器 CPU 加速卡 算力卡 板卡 显卡 独立显卡 集成显卡
英伟达 AMD 英特尔 台积电 三星电子 中芯国际 华虹 长江存储 长鑫存储 兆易创新 寒武纪
海光 龙芯 飞腾 鲲鹏 昇腾 壁仞 燧原 摩尔线程 沐曦 芯原 韦尔 北方华创 中微 上海微电子
""",
    "consumer": """
手机 智能手机 旗舰机 折叠屏 折叠手机 竖折 横折 三折叠 屏下摄像头 挖孔屏 直屏 曲面屏
高刷屏 护眼屏 OLED AMOLED LCD MiniLED MicroLED 亮度 峰值亮度 色域 色准 调光 高频调光
影像 主摄 超广角 长焦 潜望长焦 一英寸 大底 光圈 光学防抖 计算摄影 夜景 人像 视频拍摄
电池 硅碳负极 固态电池 钠离子电池 快充 超级快充 无线充电 反向充电 续航 充电头 充电宝
卫星通信 卫星通话 eSIM NFC 蓝牙 Wi-Fi 7 Wi-Fi 6 USB-C 雷电接口 红外 马达 扬声器
防水 防尘 轻薄 重量 手感 中框 钛金属 玻璃 陶瓷 素皮 配色 联名 限定版
苹果 iPhone iPad Mac MacBook Apple Watch AirPods Vision Pro iOS macOS watchOS 芯片 A系列 M系列
华为 鸿蒙 HarmonyOS 麒麟 昇腾 盘古 问界 智界 享界 尊界  Mate Pura nova 畅享
小米 澎湃OS 红米 Redmi 小米汽车 SU7 YU7 米家 小爱同学
OPPO vivo 荣耀 一加 真我 iQOO 魅族 努比亚 红魔 中兴 传音 三星 索尼 谷歌 Pixel
""",
    "auto": """
汽车 新能源汽车 电动车 纯电 插混 增程 混动 油车 燃油车 比亚迪 特斯拉 蔚来 小鹏 理想
问界 智界 享界 尊界 小米汽车 极氪 领克 吉利 长城 长安 奇瑞 广汽 上汽 东风 一汽
宁德时代 弗迪 电池 固态电池 半固态电池 磷酸铁锂 三元锂 刀片电池 4680 电池包 换电
超充 快充 800V 900V 充电桩 补能 续航 能耗 电耗 风阻 零百加速 底盘 悬架 空气悬架
智能驾驶 辅助驾驶 自动驾驶 城市NOA 高速NOA 端到端 激光雷达 毫米波雷达 4D毫米波 纯视觉
算力平台 域控制器 智能座舱 车机 车机芯片 座舱芯片 语音助手 车载大屏 HUD AR-HUD
销量 交付 产能 订单 降价 价格战 出海 欧洲 东南亚 墨西哥 关税 补贴 以旧换新
""",
    "internet": """
互联网 电商 直播电商 跨境电商 本地生活 外卖 即时零售 社区团购 出行 网约车 共享单车
社交 短视频 长视频 直播 内容平台 广告 信息流 搜索 浏览器 应用商店 支付 金融科技
云计算 公有云 私有云 混合云 SaaS PaaS IaaS 数据库 中间件 操作系统 开源 开发者 生态
阿里 阿里巴巴 淘宝 天猫 支付宝 钉钉 菜鸟 腾讯 微信 视频号 QQ 游戏 字节跳动 抖音 今日头条
TikTok 飞书 火山引擎 百度 文心一言 萝卜快跑 京东 物流 美团 大众点评 拼多多  Temu
网易 快手 滴滴 蚂蚁集团 小红书 B站 哔哩哔哩 知乎 微博 携程 去哪儿 得物 闲鱼 转转
""",
    "business": """
财报 营收 净利润 毛利率 经营利润 亏损 同比 环比 增速 估值 融资 天使轮 A轮 B轮 C轮
战略融资 并购 收购 重组 上市 IPO 招股书 市值 股价 回购 分红 裁员 招聘 组织架构
供应链 产能 良率 交付 订单 库存 渠道 经销商 直营 门店 出海 全球化 本地化 品牌
发布会 新品 预售 首销 销量 份额 渗透率 客单价 复购 用户增长 月活 日活 留存
""",
    "science": """
量子计算 量子比特 量子通信 量子芯片 核聚变 托卡马克 航天 火箭 卫星 空间站 探月 火星
载人航天 商业航天 低空经济 eVTOL 无人机 飞行汽车 生物科技 基因编辑 细胞治疗 创新药
医疗器械 脑机接口 合成生物 新材料 石墨烯 碳纤维 超导 室温超导 光伏 储能 风电 氢能
核电 电网 虚拟电厂 碳中和 碳达峰 能源转型
""",
    "policy": """
科技政策 产业政策 监管 反垄断 数据安全 个人信息保护 隐私 合规 算法备案 生成式AI管理办法
人工智能+ 新质生产力 数字经济 数据要素 东数西算 算力网络 信创 国产替代 自主可控
出口管制 实体清单 关税 补贴 以旧换新 标准 白皮书 规划 指导意见
""",
    "media": """
电影 电视剧 综艺 动漫 游戏 主机游戏 手游 电竞 音乐 演唱会 流媒体 票房 档期 版权 IP
短剧 微短剧 直播带货 网红 达人 MCN 社交平台 内容审核 创作者
""",
    "regions": """
中国 美国 欧洲 欧盟 日本 韩国 印度 东南亚 中东 沙特 阿联酋 以色列 英国 法国 德国
深圳 上海 北京 杭州 广州 成都 武汉 南京 苏州 合肥 西安 重庆 东莞 佛山 珠海 厦门
青岛 济南 郑州 长沙 福州 泉州 宁波 无锡 常州 天津 香港 台湾 新加坡 硅谷
""",
    "concepts": """
产业链 供应链 生态 平台 入口 流量 场景 落地 商业化 规模化 量产 降本 增效 国产化
智能化 电动化 网联化 共享化 数字化 云原生 开源社区 开发者生态 技术路线 架构 迭代
""",
    "life": """
生活技巧 生活小妙招 收纳 整理 清洁 除味 去污 除螨 防潮 省电 节水 家务 居家 装修
租房 买房 家电 清洁剂 断舍离 极简 时间管理 早起 睡眠 习惯 效率 通勤 宠物 养猫 养狗
植物 园艺 手工 DIY 二手 闲置 省钱 薅羊毛 优惠券 折扣 超市 购物 好物 测评 开箱
""",
    "food": """
菜谱 食谱 家常菜 快手菜 下饭菜 减脂餐 早餐 午餐 晚餐 夜宵 烘焙 面包 蛋糕 饼干
甜点 汤 炖菜 炒菜 蒸菜 凉菜 火锅 烧烤 空气炸锅 电饭煲 微波炉 食材 调味 酱汁 腌制
发酵 时令 水果 蔬菜 肉类 海鲜 牛肉 鸡肉 猪肉 鱼 虾 鸡蛋 豆腐 面条 米饭 饺子 包子
咖啡 茶 奶茶 低卡 高蛋白 膳食纤维 维生素 食品安全 预制菜 餐厅 探店
""",
    "health": """
健康 养生 减脂 减肥 增肌 健身 运动 跑步 游泳 骑行 瑜伽 拉伸 失眠 熬夜 体检 血压
血糖 血脂 心率 免疫力 蛋白质 碳水 脂肪 热量 肠道 益生菌 胃病 甲状腺 焦虑 抑郁
心理健康 药物 疫苗 感冒 过敏 护肤 防晒 口腔 牙齿 眼睛 颈椎 腰椎
""",
    "travel": """
旅行 旅游 攻略 自驾 徒步 露营 周边游 国内游 出境游 签证 机票 酒店 民宿 青旅 景点
门票 路线 Citywalk 打卡 小众 避坑 行李 高铁 航班 租车 地图 导航 季节 天气
""",
    "design": """
设计 平面设计 工业设计 UI UX 交互设计 视觉 排版 字体 配色 海报 包装 品牌 VI Logo
插画 摄影 建筑 室内设计 软装 北欧 日式 侘寂 复古 未来感 3D 渲染 动画 动效 艺术
展览 博物馆
""",
    "academic": """
论文 研究 综述 实验 数据集 算法 假设 同行评审 预印本 引用 影响因子 学术 科研 高校
实验室 博士 硕士 基金 课题 期刊 生物 物理 化学 数学 天文 地理 考古 心理 认知 神经
基因 细胞 蛋白质 量子 材料
""",
    "entertainment": """
电影 电视剧 剧集 综艺 纪录片 动画 动漫 漫画 小说 文学 音乐 歌曲 专辑 演唱会 音乐节
演员 导演 编剧 票房 收视 流媒体 首映 预告 定档 口碑 评分 颁奖 奥斯卡 戛纳 柏林
电影节
""",
    "gaming": """
游戏 主机 手游 端游 独立游戏 3A 大作 新作 公测 内测 上线 版本 更新 赛季 电竞 战队
选手 比赛 联赛 全球总决赛 任天堂 Switch PlayStation Xbox Steam Epic 米哈游 原神 崩坏
王者荣耀 和平精英
""",
    "sports": """
体育 足球 篮球 网球 羽毛球 乒乓 排球 田径 马拉松 奥运 世界杯 欧洲杯 英超 西甲 意甲
德甲 中超 CBA NBA MLB F1 赛车 冠军 决赛 半决赛 转会 球员 教练 球队 比分 赛程
""",
    "environment": """
气候 气候变化 碳排放 碳中和 碳达峰 环保 污染 空气 水质 塑料 回收 垃圾 分类 生态
生物多样性 森林 海洋 冰川 极端天气 干旱 洪水 山火 新能源 光伏 风电 储能 核电 氢能
电网 节能 可持续 ESG
""",
    "finance": """
股票 基金 债券 理财 存款 利率 汇率 通胀 通缩 美联储 央行 降息 加息 楼市 房价 房贷
保险 养老金 黄金 原油 期货 股市 A股 港股 美股 财报 营收 利润 市值 估值 投资 收益
风险 资产 配置 分红 回购 IPO
""",
}

COMPANIES = """
苹果 华为 小米 OPPO vivo 荣耀 三星 谷歌 微软 亚马逊 Meta OpenAI Anthropic 英伟达 AMD
英特尔 台积电 特斯拉 比亚迪 蔚来 小鹏 理想 问界 字节跳动 阿里巴巴 腾讯 百度 京东 美团
拼多多 网易 快手 滴滴 蚂蚁集团 宁德时代 中芯国际 长江存储 寒武纪 商汤 科大讯飞 大疆
宇树科技 智元机器人 月之暗面 智谱 MiniMax 百川智能 零一万物 DeepSeek 面壁智能
""".split()

CONCEPTS = """
大模型 芯片 手机 汽车 机器人 云计算 电商 外卖 支付 游戏 影视 音乐 社交 广告 出海
财报 发布会 供应链 自动驾驶 智能家居 操作系统 眼镜 耳机 手表 平板 电脑 服务器
""".split()

AI_DOMAINS = """
手机 PC 眼镜 玩具 教育 医疗 制药 金融 法律 办公 编程 搜索 浏览器 助手 客服 营销
视频 音乐 绘画 写作 翻译 招聘 政务 城市 交通 制造 农业 能源 零售 广告 内容
""".split()

SMART_THINGS = """
手机 手表 眼镜 音箱 家居 座舱 驾驶 制造 工厂 电网 客服 客服机器人 门锁 摄像头 电视
空调 冰箱 洗衣机 扫地机器人 穿戴 耳机 汽车 机器人
""".split()

ENGLISH = """
AI AGI LLM SLM GPT Claude Gemini Llama Qwen DeepSeek Mistral Grok Copilot Copilot+ GPU CPU
NPU TPU ASIC FPGA HBM DRAM NAND SSD OLED AMOLED LCD MiniLED MicroLED AR VR XR MR
SaaS PaaS IaaS API SDK RAG MoE RLHF DPO SFT LoRA Fine-tuning Inference Training
Agent Agents MCP Function Calling Prompt Context Token Benchmark Dataset Open Source
IPO CEO CTO CFO YOY QOQ SKU GMV DAU MAU ARPU CAGR EV PHEV BEV NOA ADAS L2 L3 L4
5G 6G Wi-Fi7 USB4 Thunderbolt NFC UWB eSIM IoT AIoT
""".split()

WEIGHTS = {
    "ai": 1.0,
    "chip": 1.0,
    "consumer": 0.9,
    "auto": 0.9,
    "internet": 0.8,
    "business": 0.7,
    "science": 0.8,
    "policy": 0.8,
    "media": 0.6,
    "regions": 0.5,
    "concepts": 0.7,
    "life": 0.55,
    "food": 0.55,
    "health": 0.6,
    "travel": 0.55,
    "design": 0.55,
    "academic": 0.6,
    "entertainment": 0.5,
    "gaming": 0.55,
    "sports": 0.5,
    "environment": 0.6,
    "finance": 0.6,
    "company": 0.8,
    "product": 0.9,
    "english": 0.7,
}


def add(store, term, category, weight):
    term = re.sub(r"\s+", " ", term.strip())
    if len(term) < 2:
        return
    key = term.lower()
    if key in store:
        if weight > store[key]["w"]:
            store[key]["w"] = round(weight, 2)
        return
    store[key] = {"t": term, "c": category, "w": round(weight, 2)}


def main():
    store = {}
    for cat, block in GROUPS.items():
        for term in block.split():
            add(store, term, cat, WEIGHTS[cat])

    for company in COMPANIES:
        add(store, company, "company", WEIGHTS["company"])
        for concept in CONCEPTS:
            add(store, f"{company}{concept}", "company", 0.62)

    for domain in AI_DOMAINS:
        add(store, f"AI{domain}", "ai", 0.85)
        add(store, f"人工智能{domain}", "ai", 0.7)

    for thing in SMART_THINGS:
        add(store, f"智能{thing}", "ai", 0.75)

    for term in ENGLISH:
        add(store, term, "english", WEIGHTS["english"])

    # Long-tail phrases that show up often in tech/business headlines.
    suffixes = ["产业链", "赛道", "概念股", "龙头", "渗透率", "出货量", "市场份额"]
    bases = ["AI", "大模型", "芯片", "半导体", "机器人", "智能驾驶", "固态电池", "折叠屏",
             "服务器", "算力", "云计算", "新能源车", "储能", "光伏", "脑机接口"]
    for base in bases:
        for suffix in suffixes:
            add(store, f"{base}{suffix}", "concepts", 0.55)

    terms = sorted(store.values(), key=lambda x: (-x["w"], x["t"]))
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", encoding="utf-8") as f:
        json.dump({"version": 1, "terms": terms}, f, ensure_ascii=False, separators=(",", ":"))
    print(f"wrote {len(terms)} terms -> {OUT}")


if __name__ == "__main__":
    main()
